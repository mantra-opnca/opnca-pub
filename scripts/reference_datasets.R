# Comparison of opnca, PKNCA, and NonCompart on two public data sets of base R:
# Theoph (oral theophylline, 12 subjects) and Indometh (intravenous bolus
# indomethacin, 6 subjects). Linear-up/log-down integration in all three
# programs and, for Theoph, terminal windows chosen by each program by its own
# default rule (at least three points, Tmax excluded; PKNCA and opnca: adjusted
# R^2 tolerance 1e-4; NonCompart: its default best-fit rule, with no minimum
# adjusted R^2).
#
# Not part of the render: run by hand with `Rscript scripts/reference_datasets.R`
# from publication/. NonCompart (CRAN, 0.8.4) must be installed. Writes
#   OUTPUTS/tables/reference-datasets-data.csv   Theoph, one row per subject and quantity
#   OUTPUTS/tables/reference-datasets-indometh.csv   Indometh AUClast, opnca and NonCompart
# NonCompart reports CL/F and Vz/F with the dose in mg and concentration in ug/L,
# so they are divided by 1000 to be in the units of the dose and concentration
# supplied to the other two programs.

suppressPackageStartupMessages({ library(PKNCA); library(opnca); library(NonCompart) })
stopifnot(basename(getwd()) == "publication")

th <- data.frame(id = sprintf("Theoph%02d", as.integer(as.character(Theoph$Subject))),
                 time = Theoph$Time, conc = Theoph$conc, dose = Theoph$Dose * Theoph$Wt)   # mg
ind <- data.frame(id = sprintf("Indometh%d", as.integer(as.character(Indometh$Subject))),
                  time = Indometh$time, conc = Indometh$conc, dose = 25)                    # mg

# ---- PKNCA ----------------------------------------------------------------
PKNCA.options(auc.method = "lin up/log down")
conc <- PKNCAconc(th, conc ~ time | id)
dos <- PKNCAdose(unique(transform(th[, c("id", "dose")], t0 = 0)), dose ~ t0 | id)
pk <- as.data.frame(pk.nca(PKNCAdata(conc, dos, intervals = data.frame(
  start = 0, end = Inf, cmax = TRUE, tmax = TRUE, clast.obs = TRUE, tlast = TRUE, auclast = TRUE,
  aumclast = TRUE, lambda.z = TRUE, half.life = TRUE, aucinf.obs = TRUE, aumcinf.obs = TRUE,
  cl.obs = TRUE, vz.obs = TRUE)))$result)

# ---- opnca ----------------------------------------------------------------
mets <- c("cmax", "tmax", "clast", "tlast", "auclast", "aumclast", "lambda_z", "half_life",
          "aucinf_obs", "aumcinf_obs", "cl_f", "vz_f")
f <- opnca(data.frame(USUBJID = th$id, ACTUAL_TIME = th$time, CONC = th$conc, DOSE = th$dose,
                      ROUTE = "extravascular"),
           metrics = mets, terminal = terminal_rules(exclude_tmax = TRUE))
on <- as.data.frame(f$results)

# ---- NonCompart -----------------------------------------------------------
nc_map <- c(CMAX = "cmax", TMAX = "tmax", CLST = "clast", TLST = "tlast", AUCLST = "auclast",
            AUMCLST = "aumclast", LAMZ = "lambda_z", LAMZHL = "half_life", AUCIFO = "aucinf_obs",
            AUMCIFO = "aumcinf_obs", CLFO = "cl_f", VZFO = "vz_f")
nc <- do.call(rbind, lapply(split(th, th$id), function(x) {
  r <- sNCA(x$time, x$conc, dose = x$dose[1], adm = "Extravascular", down = "Log", R2ADJ = 0)
  data.frame(id = x$id[1], metric = unname(nc_map), noncompart = as.numeric(r[names(nc_map)]))
}))
nc$noncompart[nc$metric %in% c("cl_f", "vz_f")] <- nc$noncompart[nc$metric %in% c("cl_f", "vz_f")] / 1000

# ---- Merge ----------------------------------------------------------------
pk_map <- c(cmax = "cmax", tmax = "tmax", clast.obs = "clast", tlast = "tlast", auclast = "auclast",
            aumclast = "aumclast", lambda.z = "lambda_z", half.life = "half_life", aucinf.obs = "aucinf_obs",
            aumcinf.obs = "aumcinf_obs", cl.obs = "cl_f", vz.obs = "vz_f")
a <- pk[pk$PPTESTCD %in% names(pk_map), c("id", "PPTESTCD", "PPORRES")]
a$metric <- unname(pk_map[a$PPTESTCD]); a <- a[, c("id", "metric", "PPORRES")]; names(a)[3] <- "pknca"
b <- on[on$metric %in% mets, c("profile_id", "metric", "value")]; names(b) <- c("id", "metric", "opnca")
m <- merge(merge(a, b, all = TRUE), nc, all = TRUE)
rd <- function(x, y) abs(x - y) / abs(y)
m$rel_opnca_pknca <- rd(m$opnca, m$pknca); m$rel_opnca_noncompart <- rd(m$opnca, m$noncompart)
write.csv(m, file.path("OUTPUTS", "tables", "reference-datasets-data.csv"), row.names = FALSE)
cat("Theoph: rows", nrow(m), "\n")
print(aggregate(cbind(rel_opnca_pknca, rel_opnca_noncompart) ~ metric, m, max))

# ---- Indometh: intravenous bolus without a time-zero sample ---------------
# opnca starts the area at the first sample; NonCompart back-extrapolates C0.
fi <- opnca(data.frame(USUBJID = ind$id, ACTUAL_TIME = ind$time, CONC = ind$conc, DOSE = ind$dose,
                       ROUTE = "iv-bolus"), metrics = "auclast")
oi <- as.data.frame(fi$results)
ni <- do.call(rbind, lapply(split(ind, ind$id), function(x) {
  r <- sNCA(x$time, x$conc, dose = x$dose[1], adm = "Bolus", down = "Log", R2ADJ = 0)
  data.frame(id = x$id[1], first_time = min(x$time), noncompart = unname(r["AUCLST"]))
}))
ni$opnca <- oi$value[match(ni$id, oi$profile_id)]
ni$rel_diff <- rd(ni$opnca, ni$noncompart)
write.csv(ni, file.path("OUTPUTS", "tables", "reference-datasets-indometh.csv"), row.names = FALSE)
print(ni)
