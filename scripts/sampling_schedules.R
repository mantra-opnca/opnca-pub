# Robustness of NCA results to lost samples, on the Theoph data set (oral theophylline,
# 12 subjects, 11 samples each).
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
#   validation/raw-schedule/runtime.csv       time of the opnca() call (median of 5 calls)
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
inner <- 2:(n_samp - 1)

# schedules: the first and last sample plus at least 2 of the interior samples
keep <- unlist(lapply(2:length(inner), function(m) combn(inner, m, simplify = FALSE)), recursive = FALSE)
keep <- lapply(keep, function(i) c(1L, i, as.integer(n_samp)))
full <- which(lengths(keep) == n_samp)
stopifnot(length(full) == 1)

profiles <- do.call(rbind, lapply(sort(unique(th$subject)), function(s) {
  x <- th[th$subject == s, ]
  do.call(rbind, lapply(seq_along(keep), function(m) {
    y <- x[keep[[m]], c("time", "conc", "dose")]
    cbind(id = sprintf("S%02d_M%03d", s, m), y)
  }))
}))
profiles$route <- "extravascular"
cat(length(keep), "schedules,", length(unique(profiles$id)), "profiles,", nrow(profiles), "rows\n")

metrics <- c("cmax", "tmax", "auclast", "lambda_z", "half_life")
run <- function() opnca(data.frame(USUBJID = profiles$id, ACTUAL_TIME = profiles$time, CONC = profiles$conc,
                                   DOSE = profiles$dose, ROUTE = profiles$route),
                        metrics = metrics, terminal = terminal_rules(exclude_tmax = TRUE))
secs <- numeric(5)
for (i in seq_along(secs)) secs[i] <- unname(system.time(fit <- run())["elapsed"])
r <- as.data.frame(fit$results)

d <- data.frame(subject = as.integer(substr(r$profile_id, 2, 3)),
                schedule = as.integer(sub(".*_M", "", r$profile_id)),
                metric = r$metric, value = r$value, status = r$status, flags = r$flags,
                stringsAsFactors = FALSE)
d$n_samples <- lengths(keep)[d$schedule]
d$k_lost <- n_samp - d$n_samples
ref <- d[d$schedule == full, c("subject", "metric", "value", "status")]
names(ref)[3:4] <- c("ref", "ref_status")
stopifnot(nrow(ref) == length(unique(th$subject)) * length(metrics), all(ref$ref_status == "ok"))
d <- merge(d, ref, by = c("subject", "metric"))
d$abs_err <- d$value - d$ref
d$rel_err <- ifelse(d$metric == "tmax", NA_real_, d$abs_err / d$ref)
d <- d[order(d$subject, d$schedule, d$metric),
       c("subject", "schedule", "n_samples", "k_lost", "metric", "value", "ref", "abs_err", "rel_err", "status", "flags")]
write.csv(d, file.path(out, "tables", "sampling-schedules-data.csv"), row.names = FALSE)

write.csv(data.frame(n_schedules = length(keep), n_profiles = length(unique(profiles$id)), repeats = length(secs),
                     seconds_median = median(secs), seconds_min = min(secs), seconds_max = max(secs),
                     opnca_version = as.character(packageVersion("opnca")), r_version = R.version.string,
                     platform = R.version$platform), file.path(raw, "runtime.csv"), row.names = FALSE)
writeLines(capture.output(sessionInfo()), file.path(raw, "sessionInfo.txt"))
cat("opnca call (median of", length(secs), "):", format(median(secs), digits = 3), "s\n")
print(table(d$status[d$metric == "lambda_z"]))
