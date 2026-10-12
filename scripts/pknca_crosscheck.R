# Comparison of opnca and PKNCA on the five-participant example of Methods
# ("Tensor-native operator non-compartmental analysis").
#
# Both programs analyze the same data (OUTPUTS/tables/cx-profiles-simple-data.csv,
# written by scripts/01_generate_tables.R) under matched policies:
#   - linear-up/log-down integration;
#   - pre-dose BLQ kept as zero, terminal BLQ dropped, internal missing bridged;
#   - the BLQ sample after the dose and before the first quantifiable one
#     (Participant 2, 0.5 h) kept as zero. PKNCA's conc.blq "first" rule does
#     this, and opnca's blq_postdose = "zero" is the matching setting; the
#     mapping is exact for this dataset only, which has no BLQ sample between
#     quantifiable ones;
#   - terminal window of at least three points, adjusted R^2 tolerance 1e-4,
#     positive slope, Tmax excluded (PKNCA default; terminal_rules(exclude_tmax = TRUE)).
#
# PKNCA is used here only as a scientific comparator. Not part of the render:
# run by hand with `Rscript scripts/pknca_crosscheck.R` from publication/.
# Writes OUTPUTS/tables/pknca-crosscheck-data.csv (one row per participant and
# metric, with both values and the relative difference).

suppressPackageStartupMessages({
  library(PKNCA)
  library(opnca)
})
stopifnot(basename(getwd()) == "publication")

d <- read.csv(file.path("OUTPUTS", "tables", "cx-profiles-simple-data.csv"))

# ---- PKNCA ---------------------------------------------------------------
pk <- d
pk$conc <- ifelse(pk$BLQ, 0, pk$CONC) # BLQ rows carry 0 plus the flag; MS rows are NA
old <- PKNCA.options(
  conc.blq = list(first = "keep", middle = "drop", last = "drop"),
  auc.method = "lin up/log down"
)
on.exit(PKNCA.options(old), add = TRUE)
conc <- PKNCAconc(pk, conc ~ ACTUAL_TIME | USUBJID)
dose <- PKNCAdose(
  transform(unique(pk[, c("USUBJID", "DOSE")]), TIME = 0), DOSE ~ TIME | USUBJID
)
intervals <- data.frame(
  start = 0, end = Inf, cmax = TRUE, tmax = TRUE, auclast = TRUE,
  lambda.z = TRUE, half.life = TRUE, aucinf.obs = TRUE
)
pk_res <- as.data.frame(pk.nca(PKNCAdata(conc, dose, intervals = intervals))$result)

# ---- opnca ---------------------------------------------------------------
map <- c(cmax = "cmax", tmax = "tmax", auclast = "auclast", lambda.z = "lambda_z",
         half.life = "half_life", aucinf.obs = "aucinf_obs")
fit <- opnca(
  d, lloq = "LLOQ", blq = "BLQ", missing = "MS", nominal_time = "NOMINAL",
  metrics = unname(map), blq_postdose = "zero",
  terminal = terminal_rules(exclude_tmax = TRUE)
)
on_res <- as.data.frame(fit$results)

# ---- Compare -------------------------------------------------------------
compare <- function(on_res) {
  rows <- do.call(rbind, lapply(names(map), function(k) {
    a <- pk_res[pk_res$PPTESTCD == k, c("USUBJID", "PPORRES")]
    b <- on_res[on_res$metric == map[[k]], c("profile_id", "value")]
    m <- merge(a, b, by.x = "USUBJID", by.y = "profile_id")
    data.frame(
      participant = m$USUBJID, metric = k, pknca = m$PPORRES, opnca = m$value,
      rel_diff = abs(m$PPORRES - m$value) / abs(m$PPORRES)
    )
  }))
  rows[order(rows$metric, rows$participant), ]
}
rows <- compare(on_res)
write.csv(rows, file.path("OUTPUTS", "tables", "pknca-crosscheck-data.csv"), row.names = FALSE)

# Diagnostic: the same comparison with opnca's default post-dose BLQ rule
# (exclude) instead of the matched one, to show where a policy difference,
# and not a numerical one, appears.
fit_default <- opnca(
  d, lloq = "LLOQ", blq = "BLQ", missing = "MS", nominal_time = "NOMINAL",
  metrics = unname(map), terminal = terminal_rules(exclude_tmax = TRUE)
)
rows_default <- compare(as.data.frame(fit_default$results))
write.csv(rows_default, file.path("OUTPUTS", "tables", "pknca-crosscheck-default-policy.csv"),
          row.names = FALSE)
cat("\nWith opnca's default post-dose BLQ rule (rows with rel_diff > 1e-8):\n")
print(rows_default[rows_default$rel_diff > 1e-8, ], row.names = FALSE)

cat(sprintf("PKNCA %s | opnca %s\n", packageVersion("PKNCA"), packageVersion("opnca")))
print(aggregate(rel_diff ~ metric, rows, max))
cat(sprintf("Largest relative difference across %d comparisons: %.2e\n",
            nrow(rows), max(rows$rel_diff)))
