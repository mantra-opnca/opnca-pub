# Comparison of opnca, PKNCA, and NonCompart on two public data sets of base R:
# Theoph (oral theophylline, 12 subjects) and Indometh (intravenous bolus
# indomethacin, 6 subjects, first sample at 0.25 h, so no concentration at the dose
# time). Linear-up/log-down integration in all three programs and terminal windows
# chosen by each program by its own default rule (at least three points, Tmax
# excluded; PKNCA and opnca: adjusted R^2 tolerance 1e-4; NonCompart: its default
# best-fit rule, with no minimum adjusted R^2). For Indometh every program
# back-extrapolates C0 from the first two samples (opnca default policy, NonCompart
# `Bolus`; PKNCA: its own C0 estimator, added to the profile at time zero).
#
# Not part of the render: run by hand with `Rscript scripts/reference_datasets.R`
# from publication/. NonCompart (CRAN, 0.8.4) must be installed. Writes
#   OUTPUTS/tables/reference-datasets-data.csv  one row per data set, subject, and quantity
# NonCompart reports CL/F, Vz/F, CL and Vz with the dose in mg and concentration in
# ug/L, so they are divided by 1000 to be in the units of the dose and concentration
# supplied to the other two programs.

suppressPackageStartupMessages({ library(PKNCA); library(opnca); library(NonCompart) })
stopifnot(basename(getwd()) == "publication")
cat("opnca", as.character(packageVersion("opnca")), "| PKNCA", as.character(packageVersion("PKNCA")),
    "| NonCompart", as.character(packageVersion("NonCompart")), "\n")

th <- data.frame(id = sprintf("Theoph%02d", as.integer(as.character(Theoph$Subject))),
                 time = Theoph$Time, conc = Theoph$conc, dose = Theoph$Dose * Theoph$Wt,   # mg
                 route = "extravascular", dataset = "Theoph")
ind <- data.frame(id = sprintf("Indometh%d", as.integer(as.character(Indometh$Subject))),
                  time = Indometh$time, conc = Indometh$conc, dose = 25,                    # mg
                  route = "iv-bolus", dataset = "Indometh")

PKNCA.options(auc.method = "lin up/log down")

run_pknca <- function(x, iv) {
  conc <- PKNCAconc(x, conc ~ time | id)
  dos <- PKNCAdose(unique(transform(x[, c("id", "dose")], t0 = 0)), dose ~ t0 | id)
  want <- list(start = 0, end = Inf, cmax = TRUE, tmax = TRUE, clast.obs = TRUE, tlast = TRUE,
               auclast = TRUE, aumclast = TRUE, lambda.z = TRUE, half.life = TRUE,
               aucinf.obs = TRUE, aumcinf.obs = TRUE, cl.obs = TRUE, vz.obs = TRUE)
  as.data.frame(pk.nca(PKNCAdata(conc, dos, intervals = do.call(data.frame, want)))$result)
}
# PKNCA does not return areas for an intravenous profile without a concentration at the
# dose time. Its own C0 estimator (pk.calc.c0, method "logslope") is used instead: the
# estimated C0 is added to each profile as the concentration at time zero and PKNCA
# computes the areas, clearance, and volume from the completed profile.
ind_pknca <- do.call(rbind, lapply(split(ind, ind$id), function(x) {
  c0 <- pk.calc.c0(x$conc, x$time, time.dose = 0, method = "logslope")
  rbind(transform(x[1, ], time = 0, conc = c0), x)
}))
# Cmax, Tmax, Clast, Tlast, lambda_z and the half-life are taken from PKNCA run on the
# observed data (the added C0 would become the maximum); the areas, clearance, and volume
# from the completed profile.
from_observed <- c("cmax", "tmax", "clast.obs", "tlast", "lambda.z", "half.life")
pk_ind_obs <- run_pknca(ind, FALSE); pk_ind_obs <- pk_ind_obs[pk_ind_obs$PPTESTCD %in% from_observed, ]
pk_ind_aug <- run_pknca(ind_pknca, FALSE); pk_ind_aug <- pk_ind_aug[!pk_ind_aug$PPTESTCD %in% from_observed, ]
pk <- rbind(cbind(run_pknca(th, FALSE), dataset = "Theoph"),
            cbind(rbind(pk_ind_obs, pk_ind_aug), dataset = "Indometh"))

mets_ev <- c("cmax", "tmax", "clast", "tlast", "auclast", "aumclast", "lambda_z", "half_life",
             "aucinf_obs", "aumcinf_obs", "cl_f", "vz_f")
mets_iv <- c("cmax", "tmax", "clast", "tlast", "auclast", "aumclast", "lambda_z", "half_life",
             "aucinf_obs", "aumcinf_obs", "cl", "vz")
run_opnca <- function(x, m) {
  f <- opnca(data.frame(USUBJID = x$id, ACTUAL_TIME = x$time, CONC = x$conc, DOSE = x$dose, ROUTE = x$route),
             metrics = m, terminal = terminal_rules(exclude_tmax = TRUE))
  as.data.frame(f$results)
}
on <- rbind(cbind(run_opnca(th, mets_ev), dataset = "Theoph"), cbind(run_opnca(ind, mets_iv), dataset = "Indometh"))
on$metric[on$metric == "cl_f"] <- "cl"; on$metric[on$metric == "vz_f"] <- "vz"
flags <- unique(on[on$dataset == "Indometh" & on$metric == "auclast", c("profile_id", "flags")])
cat("opnca flags on Indometh AUClast:\n"); print(flags)

nc_map <- c(CMAX = "cmax", TMAX = "tmax", CLST = "clast", TLST = "tlast", AUCLST = "auclast",
            AUMCLST = "aumclast", LAMZ = "lambda_z", LAMZHL = "half_life", AUCIFO = "aucinf_obs",
            AUMCIFO = "aumcinf_obs")
nc <- do.call(rbind, lapply(split(rbind(th, ind), rbind(th, ind)$id), function(x) {
  iv <- x$route[1] == "iv-bolus"
  r <- sNCA(x$time, x$conc, dose = x$dose[1], adm = if (iv) "Bolus" else "Extravascular", down = "Log", R2ADJ = 0)
  v <- c(r[names(nc_map)], cl = unname(r[if (iv) "CLO" else "CLFO"]), vz = unname(r[if (iv) "VZO" else "VZFO"]))
  data.frame(id = x$id[1], dataset = x$dataset[1], metric = c(unname(nc_map), "cl", "vz"), noncompart = as.numeric(v))
}))
nc$noncompart[nc$metric %in% c("cl", "vz")] <- nc$noncompart[nc$metric %in% c("cl", "vz")] / 1000

pk_map <- c(cmax = "cmax", tmax = "tmax", clast.obs = "clast", tlast = "tlast", auclast = "auclast",
            aumclast = "aumclast", lambda.z = "lambda_z", half.life = "half_life", aucinf.obs = "aucinf_obs",
            aumcinf.obs = "aumcinf_obs", cl.obs = "cl", vz.obs = "vz")
a <- pk[pk$PPTESTCD %in% names(pk_map), c("id", "dataset", "PPTESTCD", "PPORRES")]
a$metric <- unname(pk_map[a$PPTESTCD]); a <- a[, c("id", "dataset", "metric", "PPORRES")]; names(a)[4] <- "pknca"
b <- on[, c("profile_id", "dataset", "metric", "value")]; names(b) <- c("id", "dataset", "metric", "opnca")
m <- merge(merge(a, b, all = TRUE), nc, all = TRUE)
m <- m[m$metric %in% mets_iv | m$metric %in% c("cl", "vz"), ]
rd <- function(x, y) abs(x - y) / abs(y)
m$rel_opnca_pknca <- rd(m$opnca, m$pknca); m$rel_opnca_noncompart <- rd(m$opnca, m$noncompart)
write.csv(m, file.path("OUTPUTS", "tables", "reference-datasets-data.csv"), row.names = FALSE)
cat("rows", nrow(m), "\n")
agg <- function(v) aggregate(m[[v]] ~ dataset + metric, m, function(x) if (all(is.na(x))) NA else max(x, na.rm = TRUE))
print(merge(setNames(agg("rel_opnca_pknca"), c("dataset", "metric", "opnca_vs_pknca")),
            setNames(agg("rel_opnca_noncompart"), c("dataset", "metric", "opnca_vs_noncompart")), all = TRUE), digits = 3)
