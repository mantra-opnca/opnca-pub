# Internal comparators for the sampling-schedule workload (scripts/sampling_schedules.R), all through the
# same opnca R interface and on the same machine and session:
#   tensor           one call, tensor engine (the production path used in the study)
#   tensor:blocked   one call, tensor engine with the blocked exposure layout (exposure_engine = "blocked")
#   reference:rolling one call, profile-wise reference engine with rolling sufficient statistics
#   reference:refit   one call, profile-wise reference engine refitting every suffix
#   per-profile loop  one tensor-engine opnca() call per profile, in an R loop (timed on subsets of 50,
#                     200, and 1000 profiles; a full data set is timed only if predicted to take at most
#                     BUDGET seconds, otherwise extrapolated linearly)
# The reference results are checked against the tensor results before timing.
#
# Not part of the render: run on the cloud VM with `Rscript schedule_internal_comparator.R --out DIR`.
# Writes validation/raw-schedule/internal_comparator.csv and internal_agreement.csv under DIR.

suppressPackageStartupMessages(library(opnca))
args <- commandArgs(trailingOnly = TRUE)
out <- if (length(args) >= 2 && args[1] == "--out") args[2] else stop("--out DIR required")
raw <- file.path(out, "validation", "raw-schedule"); dir.create(raw, recursive = TRUE, showWarnings = FALSE)
BUDGET <- 300
STAGES <- c(50, 200, 1000)

## profiles: identical construction to scripts/sampling_schedules.R
th <- data.frame(subject = as.integer(as.character(Theoph$Subject)), time = Theoph$Time,
                 conc = Theoph$conc, dose = Theoph$Dose * Theoph$Wt)
th <- th[order(th$subject, th$time), ]
th$k <- ave(th$time, th$subject, FUN = seq_along)
n_samp <- unique(table(th$subject)); stopifnot(length(n_samp) == 1)
n_sim <- 100
set.seed(20261021)
sched <- round(apply(matrix(th$time, nrow = n_samp), 1, median), 2); sched[1] <- 0
sim <- do.call(rbind, lapply(seq_len(n_sim), function(i) {
  ka <- 1.5 * exp(rnorm(1, 0, 0.4)); ke <- 0.15 * exp(rnorm(1, 0, 0.4)); v <- 50 * exp(rnorm(1, 0, 0.25))
  if (abs(ka - ke) < 1e-3) ka <- ka + 0.01
  t <- sort(c(0, sched[-1] * exp(rnorm(n_samp - 1, 0, 0.03))))
  conc <- 100 * ka / (v * (ka - ke)) * (exp(-ke * t) - exp(-ka * t)) * exp(rnorm(n_samp, 0, 0.10))
  conc[1] <- 0
  data.frame(subject = i, time = t, conc = conc, dose = 100, k = seq_len(n_samp))
}))
inner <- 2:(n_samp - 1)
keep <- unlist(lapply(2:length(inner), function(m) combn(inner, m, simplify = FALSE)), recursive = FALSE)
keep <- lapply(keep, function(i) c(1L, i, as.integer(n_samp)))
make_profiles <- function(x) {
  p <- do.call(rbind, lapply(sort(unique(x$subject)), function(s) {
    y <- x[x$subject == s, ]
    do.call(rbind, lapply(seq_along(keep), function(m)
      cbind(id = sprintf("S%03d_M%03d", s, m), y[keep[[m]], c("time", "conc", "dose")])))
  }))
  data.frame(USUBJID = p$id, ACTUAL_TIME = p$time, CONC = p$conc, DOSE = p$dose, ROUTE = "extravascular")
}
datasets <- list(Theoph = make_profiles(th), Simulated = make_profiles(sim))
if (nzchar(Sys.getenv("SMOKE"))) datasets <- datasets["Theoph"]          # quick local check

metrics <- c("cmax", "tmax", "auclast", "lambda_z", "half_life")
term <- terminal_rules(exclude_tmax = TRUE)
call_opnca <- function(d, engine = "tensor", ref = "rolling", exposure = "fused")
  opnca(d, metrics = metrics, terminal = term, engine = engine, reference_terminal = ref, exposure_engine = exposure)
med_time <- function(f, reps) { s <- numeric(reps); for (i in seq_len(reps)) { gc(FALSE); s[i] <- unname(system.time(r <- f())["elapsed"]) }; list(sec = median(s), r = r) }

rows <- list(); agree <- list()
add <- function(...) rows[[length(rows) + 1]] <<- data.frame(..., stringsAsFactors = FALSE)
for (ds in names(datasets)) {
  d <- datasets[[ds]]; ids <- unique(d$USUBJID); P <- length(ids)
  tt <- med_time(function() call_opnca(d), 5)
  add(dataset = ds, condition = "tensor", n_profiles = P, measured = TRUE, seconds = tt$sec, repeats = 5L, note = "")
  cat(ds, "tensor", tt$sec, "s\n")
  bb <- med_time(function() call_opnca(d, exposure = "blocked"), 5)
  add(dataset = ds, condition = "tensor:blocked", n_profiles = P, measured = TRUE, seconds = bb$sec, repeats = 5L, note = "")
  cat(ds, "tensor blocked", bb$sec, "s\n")
  {
    a <- as.data.frame(tt$r$results); b <- as.data.frame(bb$r$results)
    stopifnot(identical(a$profile_id, b$profile_id), identical(a$metric, b$metric))
    ok <- a$status == "ok" & b$status == "ok"
    rel <- abs(a$value[ok] - b$value[ok]) / pmax(abs(a$value[ok]), 1e-300)
    agree[[length(agree) + 1]] <- data.frame(dataset = ds, condition = "tensor:blocked",
      n_results = nrow(a), share_same_status = mean(a$status == b$status), max_rel_diff = max(rel))
  }
  for (ref in c("rolling", "refit")) {
    rr <- med_time(function() call_opnca(d, "reference", ref), 3)
    add(dataset = ds, condition = paste0("reference:", ref), n_profiles = P, measured = TRUE, seconds = rr$sec, repeats = 3L, note = "")
    cat(ds, "reference", ref, rr$sec, "s\n")
    a <- as.data.frame(tt$r$results); b <- as.data.frame(rr$r$results)
    stopifnot(identical(a$profile_id, b$profile_id), identical(a$metric, b$metric))
    same_status <- mean(a$status == b$status)
    ok <- a$status == "ok" & b$status == "ok"
    rel <- abs(a$value[ok] - b$value[ok]) / pmax(abs(a$value[ok]), 1e-300)
    agree[[length(agree) + 1]] <- data.frame(dataset = ds, condition = paste0("reference:", ref),
      n_results = nrow(a), share_same_status = same_status, max_rel_diff = max(rel))
  }
  ## R loop over profiles, one call each
  one <- function(sel) { sub <- d[d$USUBJID %in% sel, ]; sp <- split(sub, sub$USUBJID)
    function() for (x in sp) call_opnca(x) }
  last <- NULL
  for (n in c(STAGES, P)) {
    if (n > P) next
    if (n == P) {
      pred <- last$sec / last$n * P
      if (pred > BUDGET) {
        add(dataset = ds, condition = "per-profile loop", n_profiles = P, measured = FALSE, seconds = pred, repeats = 0L,
            note = "extrapolated from the largest subset")
        cat(ds, "loop full set extrapolated:", round(pred), "s\n"); break
      }
    }
    sel <- ids[unique(round(seq(1, P, length.out = n)))]
    reps <- if (n == P) 1L else 3L
    lt <- med_time(one(sel), reps)
    cat(sprintf("%-9s loop n=%6d  %8.2f s  (%.2f ms per profile)\n", ds, length(sel), lt$sec, 1000 * lt$sec / length(sel)))
    add(dataset = ds, condition = "per-profile loop", n_profiles = length(sel), measured = TRUE, seconds = lt$sec, repeats = reps, note = "")
    last <- list(n = length(sel), sec = lt$sec)
  }
}
tm <- do.call(rbind, rows)
tm$opnca_version <- as.character(packageVersion("opnca")); tm$r_version <- R.version.string
write.csv(tm, file.path(raw, "internal_comparator.csv"), row.names = FALSE)
ag <- do.call(rbind, agree); write.csv(ag, file.path(raw, "internal_agreement.csv"), row.names = FALSE)
print(tm[, c("dataset", "condition", "n_profiles", "measured", "seconds")]); print(ag)
