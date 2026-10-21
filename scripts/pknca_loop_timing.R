# Cost of the sampling-schedule workload (scripts/sampling_schedules.R) when it is run through the
# usual R interfaces of PKNCA and NonCompart, which analyze the profiles one after another inside a
# single call. This is the time an R user would see; it mixes language runtime, data handling, and
# implementation, so it says nothing about the tensor formulation (Discussion).
#
# Not part of the render: run on the cloud VM after sampling_schedules.R with
# `Rscript pknca_loop_timing.R --out DIR`, where DIR already holds tables/sampling-schedules-data.csv.
# The profiles are rebuilt here with the same seed and checked against that file.
#
# To keep the run short, each tool is timed on evenly spaced subsets of 50, 200, and 1000 profiles
# (3 repeats each); the full data set is timed once only if the largest subset predicts at most
# BUDGET seconds for it, and is otherwise extrapolated linearly in the number of profiles.
# Writes validation/raw-schedule/loop_timing.csv and loop_agreement.csv.

suppressPackageStartupMessages(library(opnca))
args <- commandArgs(trailingOnly = TRUE)
out <- if (length(args) >= 2 && args[1] == "--out") args[2] else stop("--out DIR required")
raw <- file.path(out, "validation", "raw-schedule")
BUDGET <- 300
STAGES <- c(50, 200, 1000)
have <- c(PKNCA = requireNamespace("PKNCA", quietly = TRUE),
          NonCompart = requireNamespace("NonCompart", quietly = TRUE))
cat("available:", paste(names(have), have, collapse = "; "), "\n")
if (have[["PKNCA"]]) PKNCA::PKNCA.options(auc.method = "lin up/log down")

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
make_profiles <- function(x) do.call(rbind, lapply(sort(unique(x$subject)), function(s) {
  y <- x[x$subject == s, ]
  do.call(rbind, lapply(seq_along(keep), function(m)
    cbind(id = sprintf("S%03d_M%03d", s, m), y[keep[[m]], c("time", "conc", "dose")])))
}))
datasets <- list(Theoph = make_profiles(th), Simulated = make_profiles(sim))

## the calls
run_pknca <- function(p) {
  conc <- PKNCA::PKNCAconc(p, conc ~ time | id)
  iv <- data.frame(start = 0, end = Inf, cmax = TRUE, tmax = TRUE, auclast = TRUE, lambda.z = TRUE, half.life = TRUE)
  as.data.frame(PKNCA::pk.nca(PKNCA::PKNCAdata(conc, intervals = iv))$result)
}
run_noncompart <- function(p) {
  NonCompart::tblNCA(p, key = "id", colTime = "time", colConc = "conc", dose = 100,
                     adm = "Extravascular", down = "Log")
}
runners <- list(PKNCA = run_pknca, NonCompart = run_noncompart)

## agreement of the loop tools with the opnca results for the subsets timed (same inputs?)
res <- read.csv(file.path(out, "tables", "sampling-schedules-data.csv"), stringsAsFactors = FALSE)
res$id <- sprintf("S%03d_M%03d", res$subject, res$schedule)
agree <- list()

timed <- function(f, p, reps) {
  s <- numeric(reps)
  for (i in seq_len(reps)) { gc(FALSE); s[i] <- unname(system.time(r <- f(p))["elapsed"]) }
  list(sec = median(s), r = r)
}
rows <- list()
for (tool in names(runners)) {
  if (!have[[tool]]) next
  for (ds in names(datasets)) {
    p <- datasets[[ds]]; ids <- unique(p$id); P <- length(ids)
    last <- NULL
    for (n in c(STAGES, P)) {
      if (n > P) next
      if (n == P) {
        pred <- last$sec / last$n * P
        if (is.null(last) || pred > BUDGET) {
          rows[[length(rows) + 1]] <- data.frame(tool = tool, dataset = ds, n_profiles = P, measured = FALSE,
            seconds = if (is.null(last)) NA_real_ else pred, repeats = 0L, note = "extrapolated from the largest subset")
          cat(tool, ds, "full set extrapolated:", round(pred), "s\n"); break
        }
      }
      sel <- ids[unique(round(seq(1, P, length.out = n)))]
      sub <- p[p$id %in% sel, ]
      reps <- if (n == P) 1L else 3L
      t <- timed(runners[[tool]], sub, reps)
      cat(sprintf("%-10s %-9s n=%6d  %8.2f s  (%.1f ms per profile)\n", tool, ds, length(sel), t$sec, 1000 * t$sec / length(sel)))
      rows[[length(rows) + 1]] <- data.frame(tool = tool, dataset = ds, n_profiles = length(sel), measured = TRUE,
        seconds = t$sec, repeats = reps, note = "")
      last <- list(n = length(sel), sec = t$sec)
      if (n == STAGES[length(STAGES)]) {                   # agreement check on the largest subset
        r <- t$r
        if (tool == "PKNCA") {
          a <- r[r$PPTESTCD == "auclast", c("id", "PPORRES")]; names(a)[2] <- "other"
          cm <- r[r$PPTESTCD == "cmax", c("id", "PPORRES")]; names(cm)[2] <- "other"
        } else {
          a <- data.frame(id = r$id, other = as.numeric(r$AUCLST)); cm <- data.frame(id = r$id, other = as.numeric(r$CMAX))
        }
        for (m in c("auclast", "cmax")) {
          o <- res[res$dataset == ds & res$metric == m, c("id", "value")]
          mm <- merge(o, if (m == "auclast") a else cm, by = "id")
          agree[[length(agree) + 1]] <- data.frame(tool = tool, dataset = ds, metric = m, n = nrow(mm),
            max_rel_diff = max(abs(mm$other - mm$value) / abs(mm$value), na.rm = TRUE))
        }
      }
    }
  }
}
tm <- do.call(rbind, rows)
tm$tool_version <- vapply(tm$tool, function(x) as.character(packageVersion(x)), "")
tm$r_version <- R.version.string
write.csv(tm, file.path(raw, "loop_timing.csv"), row.names = FALSE)
if (length(agree)) write.csv(do.call(rbind, agree), file.path(raw, "loop_agreement.csv"), row.names = FALSE)
print(tm[, c("tool", "dataset", "n_profiles", "measured", "seconds")])
if (length(agree)) print(do.call(rbind, agree))
