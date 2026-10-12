# Comparison of opnca and PKNCA on simulated profiles.
#
# 300 profiles of a one-compartment model with first-order absorption, with
# between-profile variability in absorption, elimination and volume, irregular
# actual sampling times (8 to 12 samples, jittered around a common schedule),
# and 10% proportional error. No BLQ or missing samples, so no policy has to be
# matched beyond the integration rule and the terminal-phase rule (linear-up/
# log-down; at least three points, adjusted R^2 tolerance 1e-4, Tmax excluded).
#
# Not part of the render: run by hand with `Rscript scripts/pknca_simulated.R`
# from publication/. Writes OUTPUTS/tables/pknca-simulated-data.csv (one row
# per profile and quantity, with both values).

suppressPackageStartupMessages({
  library(PKNCA)
  library(opnca)
})
stopifnot(basename(getwd()) == "publication")

set.seed(20261012)
n <- 300
dose <- 100
sched <- c(0, 0.25, 0.5, 1, 2, 3, 4, 6, 8, 12, 16, 24)
prof <- lapply(seq_len(n), function(i) {
  ka <- 1.5 * exp(rnorm(1, 0, 0.4))
  ke <- 0.15 * exp(rnorm(1, 0, 0.4))
  v <- 50 * exp(rnorm(1, 0, 0.25))
  keep <- sort(c(1, sample(2:length(sched), sample(7:11, 1))))
  t <- sched[keep] * c(1, exp(rnorm(length(keep) - 1, 0, 0.03)))
  t[1] <- 0
  t <- sort(t)
  if (abs(ka - ke) < 1e-3) ka <- ka + 0.01
  conc <- dose * ka / (v * (ka - ke)) * (exp(-ke * t) - exp(-ka * t))
  conc <- conc * exp(rnorm(length(t), 0, 0.10))
  conc[1] <- 0
  data.frame(USUBJID = sprintf("S%03d", i), ACTUAL_TIME = t, CONC = conc,
             DOSE = dose, ROUTE = "extravascular")
})
d <- do.call(rbind, prof)

# ---- PKNCA ---------------------------------------------------------------
old <- PKNCA.options(auc.method = "lin up/log down")
on.exit(PKNCA.options(old), add = TRUE)
conc <- PKNCAconc(d, CONC ~ ACTUAL_TIME | USUBJID)
dos <- PKNCAdose(unique(transform(d[, c("USUBJID", "DOSE")], TIME = 0)), DOSE ~ TIME | USUBJID)
pk_res <- as.data.frame(pk.nca(PKNCAdata(conc, dos, intervals = data.frame(
  start = 0, end = Inf, cmax = TRUE, tmax = TRUE, clast.obs = TRUE, tlast = TRUE,
  auclast = TRUE, aumclast = TRUE, lambda.z = TRUE, half.life = TRUE,
  aucinf.obs = TRUE, aumcinf.obs = TRUE, cl.obs = TRUE, vz.obs = TRUE
)))$result)

# ---- opnca ---------------------------------------------------------------
map <- c(cmax = "cmax", tmax = "tmax", clast.obs = "clast", tlast = "tlast",
         auclast = "auclast", aumclast = "aumclast", lambda.z = "lambda_z",
         half.life = "half_life", aucinf.obs = "aucinf_obs",
         aumcinf.obs = "aumcinf_obs", cl.obs = "cl_f", vz.obs = "vz_f")
fit <- opnca(d, metrics = unname(map), terminal = terminal_rules(exclude_tmax = TRUE))
on_res <- as.data.frame(fit$results)

rows <- do.call(rbind, lapply(names(map), function(k) {
  a <- pk_res[pk_res$PPTESTCD == k, c("USUBJID", "PPORRES")]
  b <- on_res[on_res$metric == map[[k]], c("profile_id", "value")]
  m <- merge(a, b, by.x = "USUBJID", by.y = "profile_id", all = TRUE)
  data.frame(profile = m$USUBJID, metric = k, pknca = m$PPORRES, opnca = m$value)
}))
rows$rel_diff <- abs(rows$pknca - rows$opnca) / abs(rows$pknca)
write.csv(rows, file.path("OUTPUTS", "tables", "pknca-simulated-data.csv"), row.names = FALSE)

cat(sprintf("PKNCA %s | opnca %s | %d profiles\n", packageVersion("PKNCA"),
            packageVersion("opnca"), n))
cat("\nProfiles with a value from one program only:\n")
print(table(metric = rows$metric, status = ifelse(is.na(rows$pknca) & is.na(rows$opnca), "both NA",
      ifelse(is.na(rows$pknca) | is.na(rows$opnca), "one NA", "both"))))
ok <- !is.na(rows$rel_diff)
print(aggregate(rel_diff ~ metric, rows[ok, ], function(x) c(n = length(x), max = max(x), n_gt_1e8 = sum(x > 1e-8))))
