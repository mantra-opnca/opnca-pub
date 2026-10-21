# Robustness of NCA results to lost samples, on the Theoph data set (oral theophylline,
# 12 subjects, 11 samples each) and on 100 simulated subjects with the same sampling structure.
#
# For every subject the first and the last sample are always kept, so that every reduced
# profile covers the same window as the full one, and every subset of at least 2 of the 9
# interior samples is analyzed (502 schedules per subject, 6,024 profiles in all, of 4 to 11
# samples). All profiles go to opnca in one call. Each result is compared with the same
# subject's result for the full profile. No schedule is selected or ranked.
#
# Not part of the render: run by hand with `Rscript scripts/sampling_schedules.R` from
# publication/, or on the cloud VM with `Rscript sampling_schedules.R --out DIR` (the
# script then writes DIR/tables and DIR/validation/raw-schedule instead of OUTPUTS/).
# Writes
#   tables/sampling-schedules-data.csv        one row per profile and metric
#   validation/raw-schedule/runtime.csv       time of the opnca() call per data set (median of 5 calls)
#   validation/raw-schedule/sessionInfo.txt

suppressPackageStartupMessages(library(opnca))

args <- commandArgs(trailingOnly = TRUE)
if (length(args) >= 2 && args[1] == "--out") {
  out <- args[2]
} else {
  stopifnot(basename(getwd()) == "publication")
  out <- "OUTPUTS"
}
dir.create(file.path(out, "tables"), recursive = TRUE, showWarnings = FALSE)
raw <- file.path(out, "validation", "raw-schedule")
dir.create(raw, recursive = TRUE, showWarnings = FALSE)

th <- data.frame(subject = as.integer(as.character(Theoph$Subject)), time = Theoph$Time,
                 conc = Theoph$conc, dose = Theoph$Dose * Theoph$Wt)        # dose in mg
th <- th[order(th$subject, th$time), ]
th$k <- ave(th$time, th$subject, FUN = seq_along)
n_samp <- unique(table(th$subject)); stopifnot(length(n_samp) == 1)

# Simulated subjects: a one-compartment model with first-order absorption, between-subject
# variability in absorption, elimination, and volume, 3% jitter of the actual times around the median
# sampling times of the Theoph subjects, and 10% proportional error (the model of
# scripts/pknca_simulated.R, with the same number of samples for every subject).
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
datasets <- list(Theoph = th, Simulated = sim)

inner <- 2:(n_samp - 1)
# schedules: the first and last sample plus at least 2 of the interior samples
keep <- unlist(lapply(2:length(inner), function(m) combn(inner, m, simplify = FALSE)), recursive = FALSE)
keep <- lapply(keep, function(i) c(1L, i, as.integer(n_samp)))
full <- which(lengths(keep) == n_samp)
stopifnot(length(full) == 1)

metrics <- c("cmax", "tmax", "auclast", "lambda_z", "half_life")
analyze <- function(x, tag) {
  profiles <- do.call(rbind, lapply(sort(unique(x$subject)), function(s) {
    y <- x[x$subject == s, ]
    do.call(rbind, lapply(seq_along(keep), function(m)
      cbind(id = sprintf("S%03d_M%03d", s, m), y[keep[[m]], c("time", "conc", "dose")])))
  }))
  profiles$route <- "extravascular"
  cat(tag, ":", length(keep), "schedules,", length(unique(profiles$id)), "profiles,", nrow(profiles), "rows\n")
  run <- function() opnca(data.frame(USUBJID = profiles$id, ACTUAL_TIME = profiles$time, CONC = profiles$conc,
                                     DOSE = profiles$dose, ROUTE = profiles$route),
                          metrics = metrics, terminal = terminal_rules(exclude_tmax = TRUE))
  secs <- numeric(5)
  for (i in seq_along(secs)) secs[i] <- unname(system.time(fit <- run())["elapsed"])
  r <- as.data.frame(fit$results)
  d <- data.frame(dataset = tag, subject = as.integer(substr(r$profile_id, 2, 4)),
                  schedule = as.integer(sub(".*_M", "", r$profile_id)),
                  metric = r$metric, value = r$value, status = r$status, flags = r$flags,
                  stringsAsFactors = FALSE)
  d$n_samples <- lengths(keep)[d$schedule]
  d$k_lost <- n_samp - d$n_samples
  ref <- d[d$schedule == full, c("subject", "metric", "value", "status")]
  names(ref)[3:4] <- c("ref", "ref_status")
  stopifnot(nrow(ref) == length(unique(x$subject)) * length(metrics))
  if (any(ref$ref_status != "ok")) cat("  full profiles without an estimate:", sum(ref$ref_status != "ok"), "\n")
  d <- merge(d, ref, by = c("subject", "metric"))
  d$abs_err <- d$value - d$ref
  d$rel_err <- ifelse(d$metric == "tmax", NA_real_, d$abs_err / d$ref)
  d <- d[order(d$subject, d$schedule, d$metric),
         c("dataset", "subject", "schedule", "n_samples", "k_lost", "metric", "value", "ref", "abs_err", "rel_err", "status", "flags")]
  list(d = d, rt = data.frame(dataset = tag, n_subjects = length(unique(x$subject)), n_schedules = length(keep),
                              n_profiles = length(unique(profiles$id)), repeats = length(secs),
                              seconds_median = median(secs), seconds_min = min(secs), seconds_max = max(secs)))
}
res <- Map(analyze, datasets, names(datasets))
d <- do.call(rbind, lapply(res, `[[`, "d")); rownames(d) <- NULL
th_ref <- d[d$dataset == "Theoph" & d$schedule == full, ]
stopifnot(all(th_ref$status == "ok"))                 # every Theoph subject has an estimate for the full profile
write.csv(d, file.path(out, "tables", "sampling-schedules-data.csv"), row.names = FALSE)

rt <- do.call(rbind, lapply(res, `[[`, "rt")); rownames(rt) <- NULL
rt$opnca_version <- as.character(packageVersion("opnca")); rt$r_version <- R.version.string; rt$platform <- R.version$platform
write.csv(rt, file.path(raw, "runtime.csv"), row.names = FALSE)
writeLines(capture.output(sessionInfo()), file.path(raw, "sessionInfo.txt"))
print(rt[, c("dataset", "n_profiles", "seconds_median")])
print(table(d$dataset[d$metric == "lambda_z"], d$status[d$metric == "lambda_z"]))
