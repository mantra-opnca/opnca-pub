# Every measured or derived number quoted in the prose of the manuscript and the
# supplements, computed from the data in OUTPUTS/ and nowhere typed by hand.
#
# Usage (in a hidden chunk at the top of a .qmd, run from publication/):
#     fct <- local({ e <- new.env(); sys.source("scripts/facts.R", envir = e); e$fct })
# and in the prose  `r fct$sc_long`.
#
# Rules:
#   * every fact is defined once, here, with the source it was read from;
#   * values are looked up by key (harness / group / condition / size, or ratio name,
#     or quantity name), never by position, and a lookup that does not return exactly
#     one value stops the build;
#   * a statement in the text that depends on the data (for example "below 1 from 384
#     samples") is checked by claim(), which stops the build if the data do not support it;
#   * the facts, as printed, are written to OUTPUTS/facts.csv (the audit trail).
#
# Data are produced by scripts/collect_benchmarks.py, benchmark_facts.py,
# collect_validation.py, policy_differences.R, pknca_simulated.R, pknca_crosscheck.R,
# reference_datasets.R and make_test_catalog.py (see OUTPUTS/validation/README.md).

source("scripts/results_data.R", local = TRUE)      # bench, bm(), bmx()

local({
  # run from publication/ (the supplements set knitr's root.dir to it)
  stopifnot(file.exists(file.path("OUTPUTS", "validation", "benchmark-ratios.csv")))
})

V <- file.path("OUTPUTS", "validation")
T_ <- file.path("OUTPUTS", "tables")
rd <- function(dir, f) read.csv(file.path(dir, f), stringsAsFactors = FALSE)

# ---------------------------------------------------------------- formatting
f_dec <- function(x, d) sprintf(paste0("%.", d, "f"), x)
f_sig <- function(x, n) {                    # 3.7, 77, 14.5, 0.17 (n significant figures)
  s <- formatC(signif(x, n), digits = n, format = "fg", flag = "#")
  s <- sub("\\.$", "", s)
  s
}
f_int <- function(x) format(round(x), big.mark = ",", scientific = FALSE, trim = TRUE)
f_pct <- function(x, d = 1) paste0(f_dec(100 * x, d), "%")
f_sci <- function(x, d = 1) {                # $1.2 \times 10^{-11}$
  if (x == 0) return("0")
  e <- floor(log10(abs(x))); m <- x / 10^e
  m <- round(m, d); if (m >= 10) { m <- m / 10; e <- e + 1 }
  sprintf("$%s \\times 10^{%d}$", f_dec(m, d), e)
}
f_range <- function(x, d, f = f_dec) paste(f(min(x), d), "to", f(max(x), d))
f_word <- function(n) c("zero","one","two","three","four","five","six","seven","eight","nine","ten","eleven","twelve")[[n + 1L]]
f_bytes <- function(x) {                     # 12.5 MB, 324 kB
  if (x >= 1e6) sprintf("%.1f MB", x / 1e6) else sprintf("%.0f kB", x / 1e3)
}

# ---------------------------------------------------------------- registry
fct <- list(); fx_num <- list(); fx_src <- list()
fact <- function(name, text, num = NA_real_, src = "") {
  stopifnot(is.character(name), length(name) == 1L, !(name %in% names(fct)),
            length(text) == 1L, !is.na(text), nzchar(text), !grepl("NA|NaN|Inf", text))
  fct[[name]] <<- text; fx_num[[name]] <<- num; fx_src[[name]] <<- src
  invisible(text)
}
claim <- function(cond, what) {
  if (!isTRUE(cond)) stop("Statement in the text is not supported by the data: ", what, call. = FALSE)
  invisible(TRUE)
}
one <- function(x, what) { stopifnot(length(x) == 1L, !is.na(x)); x }

# ---------------------------------------------------------------- data
ratios <- rd(V, "benchmark-ratios.csv")
rat <- function(name, run = "primary") one(ratios[[run]][ratios$ratio == name], name)
# all ratios whose name starts with prefix (e.g. "exposure fused/reference, N=")
rset <- function(prefix, run = "primary") {
  i <- startsWith(ratios$ratio, prefix); stopifnot(any(i)); ratios[[run]][i]
}
rsize <- function(prefix) {                  # the sizes of that sweep, from the names
  i <- startsWith(ratios$ratio, prefix); stopifnot(any(i))
  as.numeric(sub(prefix, "", ratios$ratio[i], fixed = TRUE))
}
bsum <- rd(V, "benchmark-summary.csv")
bs <- function(name) one(bsum$value[bsum$name == name], name)
vsum <- rd(V, "validation-summary.csv")
vs <- function(name) { v <- one(vsum$value[vsum$name == name], name); n <- suppressWarnings(as.numeric(v)); if (is.na(n)) v else n }
rep_bench <- rd(V, "benchmark-measurements-replicate.csv")
bmk <- function(d, harness, group, condition, size) {
  v <- d$mean_us[d$harness == harness & d$group == group & d$condition == condition & d$size == as.character(size)]
  one(v, paste(harness, group, condition, size))
}
mem <- rd(V, "terminal-memory.csv")
stopifnot(nrow(mem) == 1L)

# ============================================================ BENCHMARKS (main text)
# -- agreement before timing and repeatability
fact("agree_max", f_sci(bs("agreement_primary_max")), bs("agreement_primary_max"), "benchmark-summary.csv")
fact("agree_n", f_int(bs("agreement_primary_n")), bs("agreement_primary_n"), "benchmark-summary.csv")
fact("drift_times_median", f_pct(bs("drift_times_median")), bs("drift_times_median"), "benchmark-summary.csv: individual times")
fact("drift_ratios_median", f_pct(bs("drift_ratios_median")), bs("drift_ratios_median"), "benchmark-summary.csv: ratios")
fact("ratios_over_10", f_int(bs("ratios_over_10pct")), bs("ratios_over_10pct"), "benchmark-summary.csv")
fact("ratios_n", f_int(bs("ratios_n")), bs("ratios_n"), "benchmark-summary.csv")

# -- exposure: fused and eager relative to the profile-wise reference
fused_N <- rset("exposure fused/reference, N="); fused_T <- rset("exposure fused/reference, T=")
eager_all <- c(rset("exposure eager/reference, N="), rset("exposure eager/reference, T="))
fact("exp_N_min", f_int(min(rsize("exposure fused/reference, N="))), min(rsize("exposure fused/reference, N=")), "benchmark-ratios.csv")
fact("exp_N_max", f_int(max(rsize("exposure fused/reference, N="))), max(rsize("exposure fused/reference, N=")), "benchmark-ratios.csv")
fact("exp_T_min", f_int(min(rsize("exposure fused/reference, T="))), min(rsize("exposure fused/reference, T=")), "benchmark-ratios.csv")
fact("exp_T_max", f_int(max(rsize("exposure fused/reference, T="))), max(rsize("exposure fused/reference, T=")), "benchmark-ratios.csv")
fact("fused_N_range", f_range(fused_N, 2), NA, "benchmark-ratios.csv: exposure fused/reference, N=*")
fact("fused_T_range", f_range(fused_T, 2), NA, "benchmark-ratios.csv: exposure fused/reference, T=*")
fact("fused_all_range", f_range(c(fused_N, fused_T), 2), NA, "benchmark-ratios.csv: exposure fused/reference, all sizes")
fact("eager_range", f_range(eager_all, 1), NA, "benchmark-ratios.csv: exposure eager/reference, all sizes")
fact("eager_min", f_dec(min(eager_all), 1), min(eager_all), "benchmark-ratios.csv")
fact("eager_max", f_dec(max(eager_all), 1), max(eager_all), "benchmark-ratios.csv")

# -- layouts relative to profile-major
blk <- c(rset("layout blocked/profile-major, N="), rset("layout blocked/profile-major, T="))
blkc <- c(rset("layout blocked+conversion/profile-major, N="), rset("layout blocked+conversion/profile-major, T="))
tmj <- c(rset("layout time-major/profile-major, N="), rset("layout time-major/profile-major, T="))
tmj_rep <- c(rset("layout time-major/profile-major, N=", "replicate"), rset("layout time-major/profile-major, T=", "replicate"))
fact("blocked_range", f_range(blk, 2), NA, "benchmark-ratios.csv: layout blocked/profile-major")
fact("blocked_conv_range", f_range(blkc, 2), NA, "benchmark-ratios.csv: layout blocked+conversion/profile-major")
fact("timemajor_range", f_range(tmj, 2), NA, "benchmark-ratios.csv: layout time-major/profile-major")
tmjc <- c(rset("layout time-major+conversion/profile-major, N="), rset("layout time-major+conversion/profile-major, T="))
fact("timemajor_conv_range", f_range(tmjc, 2), NA, "benchmark-ratios.csv: layout time-major+conversion/profile-major")
claim(min(blkc) > 1 && min(tmjc) > 1, "with the rearrangement from profile-major included, both other layouts take longer than the profile-major kernel")
fact("timemajor_rep_max", f_dec(max(tmj_rep), 2), max(tmj_rep), "benchmark-ratios.csv (replicate column)")
claim(max(tmj_rep) > max(tmj), "the time-major ratio reached a higher value in the second run than in the first")
claim(max(abs(blk - 1)) < 0.05 && min(tmj) > 1, "the blocked layout is within 5% of the profile-major time and the time-major layout slower, with the same work in every layout")

# -- terminal-phase selection
tsw <- function(g, cond, size) bmk(bench, "terminal_sweep", g, cond, size)
nsps <- function(t_us, n_prof, n_samp) 1000 * t_us / (n_prof * n_samp)   # ns per profile-sample
tT <- rsize("terminal S_math, T="); tN <- rsize("terminal S_math, N=")
conds <- c("reference:refit", "reference:rolling", "tensor:eager", "tensor:staged")
n_prof_T <- 64; n_samp_N <- 24      # the fixed dimension of the two sweeps (design; see specifications)
ns_T <- sapply(conds, function(c) sapply(tT, function(t) nsps(tsw("terminal_by_time", c, t), n_prof_T, t)))
rownames(ns_T) <- tT
small <- tT <= 96; large <- tT >= 192
fact("tsw_profiles", f_int(n_prof_T), n_prof_T, "design of the terminal sweep")
fact("tsw_T_small_max", f_int(max(tT[small])), max(tT[small]), "benchmark-measurements.csv")
fact("tsw_T_large_min", f_int(min(tT[large])), min(tT[large]), "benchmark-measurements.csv")
fact("tsw_T_large_max", f_int(max(tT[large])), max(tT[large]), "benchmark-measurements.csv")
fact("ns_small_range", f_range(ns_T[small, ], 0), NA, "terminal_by_time, all four conditions, T <= 96")
fact("ns_refit_192", f_dec(ns_T[as.character(min(tT[large])), "reference:refit"], 0), NA, "terminal_by_time refit")
fact("ns_refit_1536", f_dec(ns_T[as.character(max(tT[large])), "reference:refit"], 0), NA, "terminal_by_time refit")
others <- setdiff(conds, "reference:refit")
fold_others <- sapply(others, function(c) { v <- ns_T[as.character(tT[large]), c]; max(v) / min(v) })
fact("ns_others_fold", f_dec(max(fold_others), 1), max(fold_others), "terminal_by_time: largest max/min over T >= 192 among the three other conditions")
ns_N <- sapply(tN, function(n) nsps(tsw("terminal_by_profiles_t24", "tensor:staged", n), n, n_samp_N)); names(ns_N) <- tN
fact("tsw_samples_N", f_int(n_samp_N), n_samp_N, "design of the terminal sweep")
i_min <- which.min(ns_N)
claim(all(diff(ns_N[i_min:length(ns_N)]) > 0), "time per profile-sample of staged selection rises with the number of profiles from its minimum")
fact("ns_staged_min", f_dec(ns_N[i_min], 0), ns_N[i_min], "terminal_by_profiles_t24 staged: smallest time per profile-sample")
fact("ns_staged_min_at", f_int(tN[i_min]), tN[i_min], "number of profiles at that minimum")
fact("ns_staged_max", f_dec(ns_N[length(ns_N)], 0), ns_N[length(ns_N)], "terminal_by_profiles_t24 staged at the largest batch")
fact("tN_min", f_int(min(tN)), min(tN), "benchmark-measurements.csv"); fact("tN_max", f_int(max(tN)), max(tN), "benchmark-measurements.csv")

# ratios at named sizes
tmin <- min(tT); tref <- 48; tcross <- 96; tmax <- max(tT)
sm <- function(t, run = "primary") rat(paste0("terminal S_math, T=", t), run)
se <- function(t, run = "primary") rat(paste0("terminal S_execution, T=", t), run)
sc <- function(t, run = "primary") rat(paste0("terminal S_combined, T=", t), run)
same_or_pair <- function(a, b, d, suffix_both = "in both runs", suffix_pair = "in the first and second runs") {
  x <- f_dec(a, d); y <- f_dec(b, d)
  if (x == y) paste(x, suffix_both) else paste(x, "and", y, suffix_pair)
}
fact("T_typical", f_int(tmin), tmin, "benchmark-ratios.csv: smallest profile length in the sweep")
fact("T_cross", f_int(tcross), tcross, "the profile length from which S_execution is below 1 (checked below)")
fact("T_mid", f_int(tref), tref, "the profile length at which S_execution is about 1 (checked below)")
fact("T_long", f_int(tmax), tmax, "benchmark-ratios.csv: longest profile length in the sweep")
fact("sm_typ", f_dec(sm(tmin), 2), sm(tmin), "terminal S_math at the shortest length")
fact("sm_long", f_dec(sm(tmax), 1), sm(tmax), "terminal S_math at the longest length")
fact("sm_long_int", f_dec(sm(tmax), 0), sm(tmax), "terminal S_math at the longest length, rounded to an integer")
fact("se_typ", f_dec(se(tmin), 2), se(tmin), "terminal S_execution at the shortest length")
fact("se_typ_1", f_dec(se(tmin), 1), se(tmin), "terminal S_execution at the shortest length, one decimal")
fact("se_typ_rep", f_dec(se(tmin, "replicate"), 2), se(tmin, "replicate"), "second run")
fact("se_mid", f_dec(se(tref), 2), se(tref), "terminal S_execution at the mid length")
fact("se_mid_rep", f_dec(se(tref, "replicate"), 2), se(tref, "replicate"), "second run")
fact("se_cross_runs", same_or_pair(se(tcross), se(tcross, "replicate"), 2), NA, "terminal S_execution at the crossing length, both runs")
fact("se_cross", f_dec(se(tcross), 2), se(tcross), "terminal S_execution at the crossing length")
fact("se_long", f_dec(se(tmax), 2), se(tmax), "terminal S_execution at the longest length")
fact("sc_typ", f_dec(sc(tmin), 2), sc(tmin), "terminal S_combined at the shortest length")
fact("sc_typ_1", f_dec(sc(tmin), 1), sc(tmin), "terminal S_combined at the shortest length, one decimal")
fact("sc_long", f_dec(sc(tmax), 1), sc(tmax), "terminal S_combined at the longest length")
claim(abs(se(tref) - 1) < 0.05 && abs(se(tref, "replicate") - 1) < 0.05, "S_execution is about 1 at the mid length")
claim(all(sapply(tT[tT >= tcross], se) < 1) && all(sapply(tT[tT >= tcross], se, run = "replicate") < 1), "S_execution is below 1 from the crossing length in both runs")
claim(all(sapply(tT[tT < tref], se) > 1) && all(sapply(tT[tT < tref], se, run = "replicate") > 1), "S_execution is above 1 below the mid length in both runs")
claim(abs(sm(tmin) - 1) < 0.05 && sc(tmin) < 1.1 && sc(tmin, "replicate") < 1.1, "at the typical length neither reuse of sums nor tensor execution gives a saving of more than 10%")
claim(max(sapply(tT, se)) < 1.2, "S_execution never exceeds 1.2")
claim(se(tmax) < 1 && sm(tmax) > 5, "the saving at long profiles is mathematical reuse, and the execution ratio is below 1")

# profile-count sweep (24 samples)
nS <- function(kind, n, run = "primary") rat(paste0("terminal S_", kind, ", N=", n), run)
smN <- sapply(tN, function(n) nS("math", n)); seN <- sapply(tN, function(n) nS("execution", n)); scN <- sapply(tN, function(n) nS("combined", n))
fact("smN_range", f_range(smN, 2), NA, "terminal S_math over the profile counts")
fact("seN_range", f_range(seN, 2), NA, "terminal S_execution over the profile counts")
fact("seN_max_n", f_dec(nS("execution", max(tN)), 2), nS("execution", max(tN)), "")
fact("scN_max", f_dec(nS("combined", max(tN)), 2), nS("combined", max(tN)), "terminal S_combined at the largest batch")
claim(nS("combined", max(tN)) < 1 && nS("execution", max(tN)) < 1, "S_combined and S_execution are below 1 at the largest batch")
# the batch size from which a ratio stays below 1 at every larger size, in both runs
below_from <- function(kind) {
  ok <- sapply(tN, function(n) nS(kind, n) < 1 && nS(kind, n, "replicate") < 1)
  i <- max(which(!ok)); stopifnot(i < length(tN)); tN[i + 1]
}
tN_exec_from <- below_from("execution"); tN_comb_from <- below_from("combined")
fact("tN_exec_from", f_int(tN_exec_from), tN_exec_from, "smallest batch size from which terminal S_execution is below 1 at every larger size, in both runs")
fact("tN_comb_from", f_int(tN_comb_from), tN_comb_from, "smallest batch size from which terminal S_combined is below 1 at every larger size, in both runs")
fact("seN_from_range", f_range(seN[tN >= tN_exec_from], 2), NA, "terminal S_execution from that batch size")
fact("scN_from_range", f_range(scN[tN >= tN_comb_from], 2), NA, "terminal S_combined from that batch size")
# largest absolute difference per call between a tensor implementation and its profile-wise counterpart
.pairs <- list(c("terminal_by_time", "tensor:staged", "reference:rolling"), c("terminal_by_time", "tensor:eager", "reference:rolling"),
               c("terminal_by_profiles_t24", "tensor:staged", "reference:rolling"), c("terminal_by_profiles_t24", "tensor:eager", "reference:rolling"),
               c("exposure_metrics", "tensor:fused", "reference"), c("exposure_metrics", "tensor:eager", "reference"),
               c("exposure_metrics_by_time", "tensor:fused", "reference"), c("exposure_metrics_by_time", "tensor:eager", "reference"))
.d <- unlist(lapply(.pairs, function(p) {
  a <- bench[bench$group == p[1] & bench$condition == p[2], ]; b <- bench[bench$group == p[1] & bench$condition == p[3], ]
  stopifnot(nrow(a) > 0, identical(a$size, b$size)); abs(a$mean_us - b$mean_us)
}))
fact("tensor_diff_max_ms", f_sig(max(.d) / 1000, 2), max(.d) / 1000, "benchmark-measurements.csv: largest |tensor - profile-wise| time per call over the terminal and exposure sweeps, milliseconds")

# peak allocation
fact("mem_eager", f_bytes(mem$eager_peak_bytes), mem$eager_peak_bytes, "terminal-memory.csv")
fact("mem_staged", f_bytes(mem$staged_peak_bytes), mem$staged_peak_bytes, "terminal-memory.csv")
fact("mem_ratio", f_dec(mem$eager_peak_bytes / mem$staged_peak_bytes, 0), mem$eager_peak_bytes / mem$staged_peak_bytes, "terminal-memory.csv")
fact("mem_profiles", f_int(mem$profiles), mem$profiles, "terminal-memory.csv")
fact("mem_samples", f_int(mem$samples), mem$samples, "terminal-memory.csv")

# ============================================================ VALIDATION
f_pow10 <- function(x) {                     # 10⁻¹², the power of ten that bounds x
  e <- ceiling(log10(x)); sup <- c("0"="⁰","1"="¹","2"="²","3"="³","4"="⁴","5"="⁵","6"="⁶","7"="⁷","8"="⁸","9"="⁹","-"="⁻")
  paste0("10", paste(sup[strsplit(as.character(e), "")[[1]]], collapse = ""))
}
rd1 <- function(a, b) abs(a - b) / abs(b)    # relative to the comparator, as in Supplemental 3

fact("tests_passed", f_int(vs("tests_passed")), vs("tests_passed"), "validation-summary.csv")
fact("tests_listed", f_int(vs("tests_listed")), vs("tests_listed"), "validation-summary.csv")
fact("tests_not_listed", f_int(vs("tests_not_listed")), vs("tests_not_listed"), "validation-summary.csv")
fact("fixture_cases", f_int(vs("fixture_cases_total")), vs("fixture_cases_total"), "validation-summary.csv")
claim(vs("tests_failed") == 0 && vs("fixture_cases_agree") == vs("fixture_cases_total") && vs("tobit_passed") == 1,
      "all tests, all fixture cases, and the censored terminal test passed")
claim(vs("tests_listed") + vs("tests_not_listed") == vs("tests_passed"), "listed and unlisted tests add up to the suite")

bsz <- strsplit(strsplit(as.character(vs("battery_sizes")), "; ")[[1]], "/")
bsz <- lapply(bsz, as.integer)
fact("battery_cases", f_int(vs("battery_cases")), as.numeric(vs("battery_cases")), "validation-summary.csv")
fact("battery_routes", f_word(as.integer(vs("battery_routes"))), as.numeric(vs("battery_routes")), "validation-summary.csv")
bparts <- c(sprintf("%s profile%s of %s samples", f_int(bsz[[1]][1]), if (bsz[[1]][1] == 1) "" else "s", f_int(bsz[[1]][2])),
            sapply(bsz[-1], function(z) sprintf("%s of %s", f_int(z[1]), f_int(z[2]))))
fact("battery_sizes", paste0(paste(bparts[-length(bparts)], collapse = ", "), ", and ", bparts[length(bparts)]), NA, "validation-summary.csv")

# -- 300 simulated profiles
sim <- rd(T_, "pknca-simulated-data.csv")
sim_max <- tapply(sim$rel_diff, sim$metric, function(x) max(x, na.rm = TRUE))
sim_zero <- names(sim_max)[sim_max == 0]
claim(setequal(sim_zero, c("cmax", "tmax", "clast.obs", "tlast")), "no difference for Cmax, Tmax, Clast, and Tlast")
sim_other <- sim_max[setdiff(names(sim_max), c(sim_zero, "aumclast", "aumcinf.obs"))]
lz <- sim[sim$metric == "lambda.z", ]
claim(sum(xor(is.na(lz$pknca), is.na(lz$opnca))) == 0, "both programs or neither estimated lambda_z for every simulated profile")
fact("sim_n", f_int(length(unique(sim$profile))), length(unique(sim$profile)), "pknca-simulated-data.csv")
fact("sim_aumclast", f_sci(sim_max[["aumclast"]]), sim_max[["aumclast"]], "pknca-simulated-data.csv")
fact("sim_aumcinf", f_sci(sim_max[["aumcinf.obs"]]), sim_max[["aumcinf.obs"]], "pknca-simulated-data.csv")
fact("sim_other", f_sci(max(sim_other)), max(sim_other), "pknca-simulated-data.csv: AUC, lambda_z, half-life, CL/F, Vz/F")
fact("sim_lz_none", f_int(sum(is.na(lz$pknca) & is.na(lz$opnca))), sum(is.na(lz$pknca) & is.na(lz$opnca)), "pknca-simulated-data.csv")

# -- fixtures and the five participants (matched rule)
fxa <- rd(V, "pknca-fixture-agreement.csv")
fx_rel <- max(rd1(fxa$tensor, fxa$comparator), rd1(fxa$reference, fxa$comparator))
m5 <- rd(T_, "pknca-crosscheck-data.csv")
fact("fixtures_max", f_sci(fx_rel), fx_rel, "pknca-fixture-agreement.csv")
fact("five_max", f_sci(max(m5$rel_diff)), max(m5$rel_diff), "pknca-crosscheck-data.csv")
fact("five_n", f_int(length(unique(m5$participant))), length(unique(m5$participant)), "pknca-crosscheck-data.csv")

# -- the censored terminal fit
tbt <- rd(V, "tobit-agreement.csv"); tbt$rel <- rd1(tbt$opnca, tbt$comparator)
tmx <- tbt[which.max(tbt$rel), ]
fact("tobit_max", f_sci(tmx$rel), tmx$rel, "tobit-agreement.csv")
fact("tobit_metric", c(sigma = "residual standard deviation", slope = "slope", intercept = "intercept", half_life = "half-life")[[tmx$metric]], NA, "tobit-agreement.csv")

# -- Theoph and Indometh
th <- rd(T_, "reference-datasets-data.csv")
thp <- th[th$dataset == "Theoph", ]; ind <- th[th$dataset == "Indometh", ]
fact("theoph_n", f_int(length(unique(thp$id))), length(unique(thp$id)), "reference-datasets-data.csv")
fact("indometh_n", f_int(length(unique(ind$id))), length(unique(ind$id)), "reference-datasets-data.csv")
fact("ref_quantities", f_int(length(unique(thp$metric))), length(unique(thp$metric)), "reference-datasets-data.csv")
fact("theoph_pknca", f_sci(max(thp$rel_opnca_pknca, na.rm = TRUE)), NA, "reference-datasets-data.csv")
fact("theoph_nc", f_sci(max(thp$rel_opnca_noncompart, na.rm = TRUE)), NA, "reference-datasets-data.csv")
claim(max(thp$rel_opnca_pknca[thp$metric == "lambda_z"], thp$rel_opnca_noncompart[thp$metric == "lambda_z"], na.rm = TRUE) < 1e-9,
      "all three programs selected the same terminal window for every Theoph profile")
imx <- function(m, col) max(ind[[col]][ind$metric == m], na.rm = TRUE)
fact("ind_auc_pknca", f_sci(imx("auclast", "rel_opnca_pknca")), NA, "reference-datasets-data.csv")
fact("ind_aumc_pknca", f_sci(imx("aumclast", "rel_opnca_pknca")), NA, "reference-datasets-data.csv")
fact("ind_auc_nc", f_sci(imx("auclast", "rel_opnca_noncompart")), NA, "reference-datasets-data.csv")
fact("ind_aumc_nc", f_sci(imx("aumclast", "rel_opnca_noncompart")), NA, "reference-datasets-data.csv")
win_dep <- c("aucinf_obs", "aumcinf_obs", "cl", "half_life", "lambda_z", "vz")      # depend on the terminal window
ind_w <- ind[ind$metric %in% win_dep, ]
ind_prof <- tapply(pmax(ind_w$rel_opnca_pknca, ind_w$rel_opnca_noncompart), ind_w$id, max)
differs <- names(ind_prof)[ind_prof > 1e-9]
claim(length(differs) == 1L, "exactly one Indometh profile has a different terminal window")
fact("ind_agree_n", f_word(sum(ind_prof <= 1e-9)), sum(ind_prof <= 1e-9), "reference-datasets-data.csv: profiles with the same window")
fact("ind_agree_max", f_sci(max(ind_prof[ind_prof <= 1e-9])), NA, "reference-datasets-data.csv: those profiles")
fact("ind_diff_subject", sub("Indometh", "", differs), NA, "reference-datasets-data.csv")
fact("ind_diff_max", f_pct(max(ind_prof[differs])), max(ind_prof[differs]), "reference-datasets-data.csv: window-dependent quantities of that profile")
ind_lz <- ind[ind$id == differs & ind$metric == "lambda_z", ]
fact("ind_diff_lz", f_pct(ind_lz$rel_opnca_noncompart), ind_lz$rel_opnca_noncompart, "reference-datasets-data.csv: lambda_z of that profile against NonCompart")

# -- policy differences
pd <- rd(V, "policy-differences.csv"); pdv <- function(n) one(pd$value[pd$name == n], n)
fact("pol_aumc_exact", f_dec(pdv("linear_aumclast_exact"), 3), pdv("linear_aumclast_exact"), "policy-differences.csv")
fact("pol_aumc_pknca", f_dec(pdv("linear_aumclast_pknca"), 3), pdv("linear_aumclast_pknca"), "policy-differences.csv")
dp <- rd(T_, "pknca-crosscheck-default-policy.csv")
dpd <- dp[dp$rel_diff > 1e-9, ]
claim(nrow(dpd) == 2L && all(dpd$participant == dpd$participant[1]) && setequal(dpd$metric, c("auclast", "aucinf.obs")),
      "the default post-dose BLQ rule changes AUClast and AUCinf of one participant only")
pol <- function(metric, col) one(dpd[[col]][dpd$metric == metric], metric)
fact("pol_participant", sub("P", "", dpd$participant[1]), NA, "pknca-crosscheck-default-policy.csv")
fact("pol_auclast_opnca", f_dec(pol("auclast", "opnca"), 2), NA, "pknca-crosscheck-default-policy.csv")
fact("pol_aucinf_opnca", f_dec(pol("aucinf.obs", "opnca"), 2), NA, "pknca-crosscheck-default-policy.csv")
fact("pol_auclast_pknca", f_dec(pol("auclast", "pknca"), 2), NA, "pknca-crosscheck-default-policy.csv")
fact("pol_aucinf_pknca", f_dec(pol("aucinf.obs", "pknca"), 2), NA, "pknca-crosscheck-default-policy.csv")
fact("pol_auclast_pct", f_pct(pol("auclast", "rel_diff"), 2), NA, "pknca-crosscheck-default-policy.csv")
fact("pol_aucinf_pct", f_pct(pol("aucinf.obs", "rel_diff"), 2), NA, "pknca-crosscheck-default-policy.csv")

# -- the bound quoted in the Abstract: every comparison that is not a difference of convention
conv_free <- c(sim_max[["aumclast"]], sim_max[["aumcinf.obs"]], max(sim_other), fx_rel, max(m5$rel_diff),
               max(thp$rel_opnca_pknca, thp$rel_opnca_noncompart, na.rm = TRUE), max(ind_prof[ind_prof <= 1e-9]),
               imx("auclast", "rel_opnca_pknca"), imx("aumclast", "rel_opnca_pknca"),
               imx("auclast", "rel_opnca_noncompart"), imx("aumclast", "rel_opnca_noncompart"))
fact("agree_bound", f_pow10(max(conv_free)), max(conv_free), "largest relative difference over the comparisons without a difference of convention")
claim(max(conv_free) < 1e-12, "comparisons agree to within 1e-12 apart from differences of convention")

# ============================================================ VERSIONS
# The versions stated are those that produced the results, read from the records of the runs. They never
# come from the opnca repository as it is now or from the installed R package, since a later release did
# not produce these numbers and changes to the tool alone must not change the text.
.crate_versions <- function(dir) {
  x <- unlist(lapply(list.files(dir, pattern = "\\.txt$", full.names = TRUE), readLines, warn = FALSE))
  m <- regmatches(x, regexpr("Compiling opnca-[a-z-]+ v[0-9]+\\.[0-9]+\\.[0-9]+", x))
  m <- m[!grepl("opnca-terminal-sweep ", m, fixed = TRUE)]   # the standalone sweep harness is versioned 0.0.0
  unique(sub(".* v", "", m))
}
.run_dirs <- list.dirs(V, recursive = FALSE)
.run_dirs <- .run_dirs[startsWith(basename(.run_dirs), "raw")]
.run_versions <- Filter(length, setNames(lapply(.run_dirs, .crate_versions), basename(.run_dirs)))
core_version <- unique(unlist(.run_versions))
claim(length(core_version) == 1L, "every benchmark and validation run compiled the same version of the opnca crates")
.pf_runs <- read.csv(file.path(V, "platforms.csv"), stringsAsFactors = FALSE)
claim(all(c("raw", paste0("raw-", .pf_runs$tag[.pf_runs$role == "primary"])) %in% names(.run_versions)),
      "the version is recorded by the validation run and by the first benchmark run on every processor")
.prov <- read.csv(file.path("OUTPUTS", "provenance_demo.csv"), stringsAsFactors = FALSE)
claim(all(.prov$opnca == paste("opnca", core_version)), "the provenance demonstration ran the same version of opnca")
r_version <- unique(read.csv(file.path(V, "raw-schedule", "runtime.csv"), stringsAsFactors = FALSE, colClasses = c(opnca_version = "character"))$opnca_version)
claim(length(r_version) == 1L, "the timed calls of the R interface used one version of the package")
fact("core_version", core_version, NA, "OUTPUTS/validation/raw*/: version of the opnca crates compiled by the benchmark and validation runs")
fact("r_version", r_version, NA, "raw-schedule/runtime.csv: version of the opnca R interface used for the timed calls")

# ============================================================ WORKED EXAMPLE (Methods)
source("scripts/cx_matrices.R", local = TRUE)
.auc <- cx_auc_example(); .term <- cx_terminal_example()
fact("ex_lin_totals", sprintf("%.2f, %.2f, and %.2f", .auc$auc_lin[1], .auc$auc_lin[2], .auc$auc_lin[3]), NA,
     "cx_auc_example(): linear AUC of P1, P4, P5")
claim(all(.auc$auc_hyb < .auc$auc_lin), "the log-down segments reduce the area of all three participants")
fact("ex_term_starts", paste0(paste(f_dec(.term$starts[-length(.term$starts)], 2), collapse = ", "), ", and ", f_dec(.term$starts[length(.term$starts)], 2)), NA,
     "cx_terminal_example(): start times of the five suffixes")
.best <- which.max(.term$scores[, "adj_r2"])
.within <- sum(.term$scores[, "adj_r2"] >= max(.term$scores[, "adj_r2"]) - 1e-4)
.n_best <- unname(.term$stats[.term$stats[, "n"] >= 3, "n"][.best])
claim(.within == 1L && .best == which.max(.term$scores[, "adj_r2"]), "the best window is the only one within tolerance")
fact("ex_lambda", f_dec(.term$scores[.best, "lambda_z"], 3), .term$scores[.best, "lambda_z"], "cx_terminal_example(): selected lambda_z")
fact("ex_half_life", f_dec(log(2) / .term$scores[.best, "lambda_z"], 2), log(2) / .term$scores[.best, "lambda_z"], "cx_terminal_example(): selected half-life")
fact("ex_points", c("1"="one","2"="two","3"="three","4"="four","5"="five")[[as.character(.n_best)]], .n_best, "cx_terminal_example(): points in the selected window")

# ============================================================ SUPPLEMENT 2 (benchmarks)
f_list <- function(x, f = f_int) { x <- sort(unique(x)); n <- length(x)
  if (n == 1) f(x) else if (n == 2) paste(f(x), collapse = " and ") else paste0(paste(f(x[-n]), collapse = ", "), ", and ", f(x[n])) }
f_pct_range <- function(x, d = 0) paste(f_pct(min(x), d), "to", f_pct(max(x), d))
f_prange <- function(x, d) if (f_pct(min(x), d) == f_pct(max(x), d)) f_pct(min(x), d) else f_pct_range(x, d)
fact("grid_exp_N", f_list(rsize("exposure fused/reference, N=")), NA, "benchmark-ratios.csv")
fact("grid_exp_T", f_list(rsize("exposure fused/reference, T=")), NA, "benchmark-ratios.csv")
fact("grid_seg_T", f_list(rsize("segment tree factor, T=")), NA, "benchmark-ratios.csv")
fact("grid_term_T", f_list(tT), NA, "benchmark-ratios.csv")
apso_N <- rsize("apso/fused, N="); apso_T <- rsize("apso/fused, T=")
apso_group <- unique(bench$group[bench$harness == "exposure_apso" & grepl("by_time", bench$group)])
fact("apso_fused_range", f_range(c(rset("apso/fused, N="), rset("apso/fused, T=")), 1), NA, "benchmark-ratios.csv: apso/fused, all sizes")
fact("apso_N_min", f_int(min(apso_N)), NA, "benchmark-ratios.csv"); fact("apso_N_max", f_int(max(apso_N)), NA, "benchmark-ratios.csv")
fact("apso_T_min", f_int(min(apso_T)), NA, "benchmark-ratios.csv"); fact("apso_T_max", f_int(max(apso_T)), NA, "benchmark-ratios.csv")
.st <- bench[bench$group == "segment_tree_point_update", ]
.st16 <- min(.st$size)
.st_gain <- .st$mean_us[.st$condition == "full_recompute" & .st$size == .st16] - .st$mean_us[.st$condition == "segment_tree_update" & .st$size == .st16]
fact("apso_upd_gain_us", f_dec(.st_gain, 1), .st_gain, "benchmark-measurements.csv: time saved per point update by the segment tree against recomputation, smallest profile length, microseconds")
fact("apso_upd_len", f_int(.st16), .st16, "benchmark-measurements.csv: smallest profile length of the point-update timing")
claim(.st_gain < 1, "at the smallest profile length the segment tree saves less than a microsecond per update")
fact("apso_T_profiles", sub(".*_n", "", apso_group), NA, "benchmark-measurements.csv: group name of the exposure_apso sweep over samples")

fact("ci_width_median", f_pct(bs("ci_width_median"), 1), bs("ci_width_median"), "benchmark-summary.csv")
fact("ci_width_max", f_pct(bs("ci_width_max"), 0), bs("ci_width_max"), "benchmark-summary.csv")

# ratios whose second run differs from the first by more than 10%, in words
over10 <- ratios$ratio[ratios$drift_max > .10 & !grepl("us,|ns per|total ms", ratios$ratio)]
claim(length(over10) == bs("ratios_over_10pct"), "the list of ratios above 10% has the counted length")
kinds <- c("terminal S_execution, T=" = "the ratio attributed to tensor execution at %s samples",
           "terminal S_math, T=" = "the ratio attributed to mathematical reuse at %s samples",
           "terminal S_combined, T=" = "the combined ratio at %s samples",
           "exposure eager/reference, T=" = "the eager-to-reference ratio at %s samples",
           "exposure fused/reference, T=" = "the fused-to-reference ratio at %s samples",
           "layout time-major/profile-major, N=" = "the time-major layout at %s profiles",
           "layout blocked/profile-major, N=" = "the blocked layout at %s profiles")
phr <- c()
for (k in names(kinds)) {
  hit <- over10[startsWith(over10, k)]
  if (length(hit)) phr <- c(phr, sprintf(kinds[[k]], f_list(as.numeric(sub(k, "", hit, fixed = TRUE)))))
}
claim(all(sapply(over10, function(r) any(startsWith(r, names(kinds))))), "every ratio above 10% has a description in facts.R")
fact("over10_list", if (length(phr)) paste0(paste(phr[-length(phr)], collapse = ", "), if (length(phr) > 1) ", and " else "", phr[length(phr)]) else "none", NA, "benchmark-ratios.csv: drift_max > 10%")
fact("over10_sentence", if (length(over10)) sprintf("%s of the %s ratios differed by more than 10%% (%s); these are the quantities for which a second value or a range is given in the main text", f_int(length(over10)), f_int(bs("ratios_n")), fct$over10_list)
                        else sprintf("none of the %s ratios differed by more than 10%%", f_int(bs("ratios_n"))), NA, "benchmark-ratios.csv: drift_max > 10%, in words")


# ============================================================ OTHER PROCESSORS (Supplement 2, Results, Discussion)
# The primary result is the first complete run on one Google Compute Engine virtual machine (PRIMARY of
# scripts/collect_benchmarks.py). The same harnesses were run on two other server processors, each twice, and with the
# code built for the processor (scripts/cloud_bench.sh, tidied by scripts/collect_platforms.py).
primary_tag <- "c3"
plat <- rd(V, "platforms.csv")
pr <- rd(V, "benchmark-platform-ratios.csv")
psum <- rd(V, "benchmark-platform-summary.csv")
ps <- function(name) one(psum$value[psum$name == name], name)
prat <- function(name, tag) one(pr[[make.names(tag)]][pr$ratio == name], paste(name, tag))
# the primary run in benchmark-ratios.csv and the same run in the platform table must be one and the same
claim(isTRUE(all.equal(unname(sapply(ratios$ratio, prat, tag = primary_tag)), ratios$primary)), "the primary run is the first baseline run of the primary processor")
claim(isTRUE(all.equal(unname(sapply(ratios$ratio, prat, tag = paste0(primary_tag, "-rep"))), ratios$replicate)), "the replicate is the second baseline run of the primary processor")
claim(plat$role[plat$tag == primary_tag] == "primary", "the primary processor has a baseline run")
firsts <- plat$tag[plat$role == "primary"]                       # first baseline run on each processor
others <- setdiff(firsts, primary_tag)                            # the processors other than the primary
stopifnot(length(others) >= 1L)
cloud_se <- function(t) sapply(others, function(g) prat(paste0("terminal S_execution, T=", t), g))
cloud_sm <- function(t) sapply(others, function(g) prat(paste0("terminal S_math, T=", t), g))
cloud_sc <- function(t) sapply(others, function(g) prat(paste0("terminal S_combined, T=", t), g))
allp <- c(primary_tag, others)
all_rat <- function(name) sapply(allp, function(g) prat(name, g))
cpu_name <- function(x) trimws(gsub("\\(R\\)|CPU @.*$|Processor", "", x))
art_name <- function(x) paste("an", ifelse(grepl("Neoverse", x), paste("Arm", x), x))
cpus <- art_name(cpu_name(plat$cpu[match(others, plat$tag)]))
fact("pl_primary_tag", primary_tag, NA, "tag of the primary run (scripts/collect_benchmarks.py PRIMARY)")
fact("pl_primary_cpu", sub("^an ", "", art_name(cpu_name(plat$cpu[plat$tag == primary_tag]))), NA, "platforms.csv: lscpu model name of the primary processor")
fact("pl_primary_type", plat$machine_type[plat$tag == primary_tag], NA, "platforms.csv: machine type of the primary run")
fact("pl_primary_zone", plat$zone[plat$tag == primary_tag], NA, "platforms.csv: zone of the primary run")
fact("pl_primary_rustc", plat$rustc[plat$tag == primary_tag], NA, "platforms.csv: rustc of the primary run")
fact("pl_n", f_word(length(others)), length(others), "platforms.csv: processors other than the primary one")
fact("pl_n_all", f_word(length(others) + 1L), length(others) + 1L, "platforms.csv: processors including the primary one")
fact("pl_cpus", if (length(cpus) == 1L) cpus else if (length(cpus) == 2L) paste(cpus, collapse = " and ") else paste0(paste(cpus[-length(cpus)], collapse = ", "), ", and ", cpus[length(cpus)]), NA, "platforms.csv: lscpu model names of the other processors")
fact("pl_n_runs_all", if (nrow(plat) <= 12) f_word(nrow(plat)) else f_int(nrow(plat)), nrow(plat), "platforms.csv: complete runs of the timing harnesses, all processors")
vc <- unique(plat$vcpu); stopifnot(length(vc) == 1L)
fact("pl_vcpu", f_word(as.integer(vc)), as.integer(vc), "platforms.csv: virtual CPUs of the machine types")
fact("pl_se_typ", f_range(cloud_se(tmin), 2), NA, "benchmark-platform-ratios.csv: S_execution at the shortest length, other processors")
fact("pl_se_mid", f_range(cloud_se(tref), 2), NA, "benchmark-platform-ratios.csv: S_execution at the mid length, other processors")
fact("pl_se_max", f_dec(max(sapply(tT, function(t) max(c(se(t), cloud_se(t))))), 2), NA, "benchmark-platform-ratios.csv: largest S_execution over the lengths and all processors")
fact("pl_sm_typ", f_range(cloud_sm(tmin), 2), NA, "benchmark-platform-ratios.csv: S_math at the shortest length, other processors")
fact("pl_sm_long", f_range(cloud_sm(tmax), 1), NA, "benchmark-platform-ratios.csv: S_math at the longest length, other processors")
fact("pl_sm_long_all", f_range(all_rat(paste0("terminal S_math, T=", tmax)), 1), NA, "benchmark-platform-ratios.csv: S_math at the longest length, all processors")
fact("pl_sc_typ", f_range(cloud_sc(tmin), 2), NA, "benchmark-platform-ratios.csv: S_combined at the shortest length, other processors")
fact("pl_sc_typ_all", f_range(all_rat(paste0("terminal S_combined, T=", tmin)), 2), NA, "benchmark-platform-ratios.csv: S_combined at the shortest length, all processors")
fact("pl_sc_long", f_range(cloud_sc(tmax), 1), NA, "benchmark-platform-ratios.csv: S_combined at the longest length, other processors")
fact("pl_sc_long_all", f_range(all_rat(paste0("terminal S_combined, T=", tmax)), 1), NA, "benchmark-platform-ratios.csv: S_combined at the longest length, all processors")
fact("pl_se_cross", f_range(all_rat(paste0("terminal S_execution, T=", tcross)), 2), NA, "benchmark-platform-ratios.csv: S_execution at the crossing length, all processors")
fact("pl_se_long", f_range(all_rat(paste0("terminal S_execution, T=", tmax)), 2), NA, "benchmark-platform-ratios.csv: S_execution at the longest length, all processors")
fact("pl_seN_max_n", f_range(all_rat(paste0("terminal S_execution, N=", max(tN))), 2), NA, "benchmark-platform-ratios.csv: S_execution at the largest batch, all processors")
.pl_seN <- unlist(lapply(tN[tN >= tN_exec_from], function(n) all_rat(paste0("terminal S_execution, N=", n))))
fact("pl_seN_from_range", f_range(.pl_seN, 2), NA, "benchmark-platform-ratios.csv: S_execution from that batch size, all processors")
claim(all(.pl_seN < 1), "S_execution is below 1 from that batch size on every processor")
fact("pl_fused", f_range(c(all_rat("exposure fused/reference, N=2048"), all_rat("exposure fused/reference, T=96")), 2), NA, "benchmark-platform-ratios.csv: fused / reference, all processors")
fact("pl_eager", f_range(c(all_rat("exposure eager/reference, N=2048"), all_rat("exposure eager/reference, T=96")), 1), NA, "benchmark-platform-ratios.csv: eager / reference, all processors")
fact("pl_blocked", f_range(c(all_rat("layout blocked/profile-major, N=2048"), all_rat("layout blocked/profile-major, T=24")), 2), NA, "benchmark-platform-ratios.csv: blocked / profile-major, all processors")
# builds for the processor (-C target-cpu=native) against the baseline build
nat <- plat$tag[plat$role == "native"]
terminal_names <- grep("^terminal S_", pr$ratio, value = TRUE)
ratio_names_ <- pr$ratio[!grepl("us,|ns per|total ms", pr$ratio)]
dev_native <- function(g, nms) { b <- sub("-native$", "", g); abs(sapply(nms, function(r) prat(r, g) / prat(r, b)) - 1) }
med_native <- sapply(nat, function(g) median(dev_native(g, ratio_names_)))
max_native_term <- sapply(nat, function(g) max(dev_native(g, terminal_names)))
.blk_nat <- unlist(lapply(nat, function(g) c(prat("layout blocked/profile-major, N=2048", g), prat("layout blocked/profile-major, T=24", g))))
fact("blocked_native_range", f_range(.blk_nat, 2), NA, "benchmark-platform-ratios.csv: blocked / profile-major with the code built for the processor, all processors")
claim(all(abs(.blk_nat - 1) < 0.05), "the blocked layout is within 5% of the profile-major time with the code built for the processor too")
fact("pl_native_med", f_pct_range(med_native, 0), NA, "benchmark-platform-ratios.csv: median |native / baseline - 1| over the ratios")
fact("pl_native_term_max", f_pct(max(max_native_term), 0), max(max_native_term), "benchmark-platform-ratios.csv: largest |native / baseline - 1| over the terminal ratios")
# repeatability
rep_tags <- setdiff(plat$tag[plat$role == "replicate"], paste0(primary_tag, "-rep"))
drift_cloud <- sapply(sub("-rep$", "", rep_tags), function(b) ps(paste0("drift_times_median_", b)))
fact("pl_drift", f_prange(drift_cloud, 1), NA, "benchmark-platform-summary.csv: median |second / first run - 1| of the times, other processors")
ratio_drift_cloud <- sapply(sub("-rep$", "", rep_tags), function(b) ps(paste0("drift_ratios_median_", b)))
fact("pl_drift_ratios", f_prange(ratio_drift_cloud, 1), NA, "benchmark-platform-summary.csv: median |second / first run - 1| of the ratios, other processors")
over10_cloud <- sapply(sub("-rep$", "", rep_tags), function(b) ps(paste0("drift_ratios_over_10_", b)))
fact("pl_over10_phrase", if (sum(over10_cloud) == 0) "none of the ratios" else sprintf("%s of the ratios", f_int(sum(over10_cloud))), sum(over10_cloud), "benchmark-platform-summary.csv: ratios over 10% apart between two runs, other processors, in words")
fact("pl_over10_total", f_int(sum(over10_cloud)), sum(over10_cloud), "benchmark-platform-summary.csv: ratios over 10% apart between two runs, other processors")
fact("pl_ci_med", f_prange(sapply(others, function(g) ps(paste0("ci_width_median_", g))), 2), NA, "benchmark-platform-summary.csv: median Criterion interval width, other processors")
agree_all <- psum$value[startsWith(psum$name, "agreement_max_")]
fact("pl_agree_max", f_sci(max(agree_all)), max(agree_all), "benchmark-platform-summary.csv: largest scaled difference of the agreement checks over all runs")
fact("pl_agree_n", f_int(sum(psum$value[startsWith(psum$name, "agreement_n_")])), NA, "benchmark-platform-summary.csv: agreement checks over all runs")
claim(length(unique(psum$value[startsWith(psum$name, "mem_staged_")])) == 1L, "the peak allocation of staged selection is the same on every processor")
# statements of the text that the data must support
claim(all(sapply(allp, function(g) prat(paste0("terminal S_math, T=", tmax), g)) > 5), "S_math is above 5 at the longest length on every processor")
claim(all(sapply(tT[tT >= tcross], function(t) all(c(se(t), cloud_se(t)) < 1))), "S_execution is below 1 from the crossing length on every processor")
claim(max(c(se(tmin), cloud_se(tmin))) < 1.2 && min(c(se(tmin), cloud_se(tmin))) > 1, "S_execution at the shortest length is between 1 and 1.2 on every processor")
claim(all(abs(all_rat("layout blocked/profile-major, N=2048") - 1) < 0.05), "the blocked layout is within 5% of the profile-major time on every processor")
claim(all(all_rat("exposure eager/reference, N=2048") > 1.5), "the eager implementation is more than 1.5 times the reference on every processor")
claim(max(abs(all_rat("exposure fused/reference, N=2048") - 1)) < 0.1, "the fused kernel is within 10% of the reference on every processor")
claim(all(all_rat("segment tree factor, T=1024") > 10), "the segment tree is more than 10 times faster than rebuilding at the longest profile on every processor")
claim(max(agree_all) <= 1e-9, "every agreement check of every run is within 1e-9")

# ---------------------------------------------------------------- sampling schedules
# Theoph with samples removed (scripts/sampling_schedules.R): the first and last sample of each
# subject are kept, and every subset of at least 2 of the interior samples is analyzed.
ssd_all <- rd(T_, "sampling-schedules-data.csv")
ssr_all <- rd(file.path(V, "raw-schedule"), "runtime.csv")
ssd <- ssd_all[ssd_all$dataset == "Theoph", ]
ssr <- ssr_all[ssr_all$dataset == "Theoph", ]
src_ss <- "sampling-schedules-data.csv"
ss_n_subj <- length(unique(ssd$subject)); ss_n_full <- max(ssd$n_samples); ss_n_min <- min(ssd$n_samples)
ss_k_max <- max(ssd$k_lost)
fact("ss_n_subj", f_int(ss_n_subj), ss_n_subj, src_ss)
fact("ss_n_sched", f_int(ssr$n_schedules), ssr$n_schedules, "raw-schedule/runtime.csv")
fact("ss_n_prof", f_int(ssr$n_profiles), ssr$n_profiles, "raw-schedule/runtime.csv")
fact("ss_n_full", f_int(ss_n_full), ss_n_full, src_ss)
fact("ss_n_min", f_int(ss_n_min), ss_n_min, src_ss)
fact("ss_interior", f_int(ss_n_full - 2), ss_n_full - 2, src_ss)
fact("ss_k_max", f_int(ss_k_max), ss_k_max, src_ss)
fact("ss_r_version", sub("^R version ([0-9.]+).*", "\\1", unique(ssr_all$r_version)), NA, "raw-schedule/runtime.csv")
fact("ss_opnca_version", unique(ssr_all$opnca_version), NA, "raw-schedule/runtime.csv: version of the opnca R package")
fact("ss_runtime", f_sig(ssr$seconds_median, 2), ssr$seconds_median, "raw-schedule/runtime.csv: median of the repeated calls, seconds")
claim(ssr$n_profiles == ss_n_subj * ssr$n_schedules, "the profiles are the subjects times the schedules")
claim(all(ssd$status %in% c("ok", "insufficient_data")), "every result is either estimated or lacks data")
ss_err <- function(metric, k, p = 0.5) { x <- ssd[ssd$metric == metric & ssd$k_lost == k, ]; unname(quantile(abs(x$rel_err), p)) }
ss_ok <- function(k) { x <- ssd[ssd$metric == "lambda_z" & ssd$k_lost == k, ]; mean(x$status == "ok") }
ss_same <- function(metric, k) { x <- ssd[ssd$metric == metric & ssd$k_lost == k, ]; mean(x$abs_err == 0) }
ks <- 0:ss_k_max
for (k in c(1, 3, ss_k_max)) {
  fact(paste0("ss_auc_med_k", if (k == ss_k_max) "max" else k), f_pct(ss_err("auclast", k), 1), ss_err("auclast", k), src_ss)
}
fact("ss_auc_p95_k3", f_pct(ss_err("auclast", 3, 0.95), 1), ss_err("auclast", 3, 0.95), src_ss)
fact("ss_cmax_same_k1", f_pct(ss_same("cmax", 1), 0), ss_same("cmax", 1), src_ss)
fact("ss_cmax_same_k3", f_pct(ss_same("cmax", 3), 0), ss_same("cmax", 3), src_ss)
# the maximum is an interior sample in every full profile, so Cmax changes exactly when that sample is among those lost
cm3 <- ssd[ssd$metric == "cmax" & ssd$k_lost == 3 & ssd$abs_err != 0, ]
fact("ss_cmax_chg_med_k3", f_pct(median(abs(cm3$rel_err)), 0), median(abs(cm3$rel_err)), "sampling-schedules-data.csv: median |relative change| of Cmax among the profiles in which it changed, 3 samples lost")
claim(all(ssd$metric != "cmax" | ssd$k_lost != 0 | ssd$abs_err == 0), "Cmax of the full profile is reproduced")
claim(all(sapply(1:ss_k_max, function(k) abs(ss_same("cmax", k) - (ss_n_full - 2 - k) / (ss_n_full - 2)) < 1e-9)),
      "the share of profiles with an unchanged Cmax equals the share of random subsets that keep the interior sample holding the maximum")
ok_k <- sapply(ks, ss_ok)
ss_k_all <- max(ks[ok_k == 1]); ss_k_90 <- min(ks[ok_k < 0.9])
fact("ss_lz_all_k", f_int(ss_k_all), ss_k_all, "largest number of lost samples with lambda_z estimable in every profile")
fact("ss_lz_below90_k", f_int(ss_k_90), ss_k_90, "smallest number of lost samples with lambda_z estimable in fewer than 90% of the profiles")
fact("ss_lz_ok_below90", f_pct(ss_ok(ss_k_90), 0), ss_ok(ss_k_90), src_ss)
fact("ss_lz_ok_kmax", f_pct(ss_ok(ss_k_max), 0), ss_ok(ss_k_max), src_ss)
lz <- ssd[ssd$metric == "lambda_z" & ssd$status == "ok" & ssd$k_lost == 3, ]
fact("ss_lz_err_med_k3", f_pct(median(abs(lz$rel_err)), 1), median(abs(lz$rel_err)), src_ss)
claim(all(diff(sapply(ks, function(k) ss_err("auclast", k))) >= 0), "the median AUClast difference does not fall with the number of lost samples")
claim(all(diff(ok_k) <= 0), "the share of profiles with lambda_z does not rise with the number of lost samples")
claim(ss_err("auclast", 0) == 0, "the full profile reproduces itself")

# the simulated subjects (same schedules, same comparison)
sim_d <- ssd_all[ssd_all$dataset == "Simulated", ]; sim_r <- ssr_all[ssr_all$dataset == "Simulated", ]
sim_n_subj <- length(unique(sim_d$subject))
fact("ss_sim_n_subj", f_int(sim_n_subj), sim_n_subj, src_ss)
fact("ss_sim_n_prof", f_int(sim_r$n_profiles), sim_r$n_profiles, "raw-schedule/runtime.csv")
fact("ss_sim_runtime", f_sig(sim_r$seconds_median, 2), sim_r$seconds_median, "raw-schedule/runtime.csv: median of the repeated calls, seconds")
sim_err <- function(k) { x <- sim_d[sim_d$metric == "auclast" & sim_d$k_lost == k, ]; unname(quantile(abs(x$rel_err), 0.5)) }
sim_ok <- function(k) { x <- sim_d[sim_d$metric == "lambda_z" & sim_d$k_lost == k, ]; mean(x$status == "ok") }
fact("ss_sim_auc_med_k3", f_pct(sim_err(3), 1), sim_err(3), src_ss)
fact("ss_sim_auc_med_kmax", f_pct(sim_err(ss_k_max), 1), sim_err(ss_k_max), src_ss)
fact("ss_sim_lz_ok_below90", f_pct(sim_ok(ss_k_90), 0), sim_ok(ss_k_90), src_ss)
fact("ss_sim_lz_ok_kmax", f_pct(sim_ok(ss_k_max), 0), sim_ok(ss_k_max), src_ss)
fact("ss_n_prof_all", f_int(ssr$n_profiles + sim_r$n_profiles), ssr$n_profiles + sim_r$n_profiles, "raw-schedule/runtime.csv: both data sets")
fact("ss_auc_med_k3_range", paste(f_pct(min(ss_err("auclast", 3), sim_err(3)), 1), "to", f_pct(max(ss_err("auclast", 3), sim_err(3)), 1)), NA, src_ss)
claim(sim_r$n_profiles == sim_n_subj * sim_r$n_schedules, "the simulated profiles are the subjects times the schedules")
claim(all(diff(sapply(ks, sim_err)) >= 0), "the median AUClast difference of the simulated subjects does not fall with the number of lost samples")
claim(all(diff(sapply(ks, sim_ok)) <= 0), "the share of simulated profiles with lambda_z does not rise with the number of lost samples")
claim(sim_ok(ss_k_90) < 0.9 && all(sapply(0:2, sim_ok) > 0.98), "the simulated subjects lose lambda_z at about the same number of lost samples as Theoph")

# the same schedules through the R interfaces of PKNCA and NonCompart (scripts/pknca_loop_timing.R):
# a call that analyzes the profiles one after another; subsets are timed and a full run is extrapolated
# when it would exceed the budget of that script
lt <- rd(file.path(V, "raw-schedule"), "loop_timing.csv")
la <- rd(file.path(V, "raw-schedule"), "loop_agreement.csv")
loop_row <- function(tool, ds) { x <- lt[lt$tool == tool & lt$dataset == ds, ]; x[which.max(x$n_profiles), ] }
loop_s <- function(tool, ds) loop_row(tool, ds)$seconds
loop_ex <- function(tool, ds) !isTRUE(loop_row(tool, ds)$measured)
for (tl in c("PKNCA", "NonCompart")) for (ds in c("Theoph", "Simulated")) {
  nm <- paste0("ss_loop_", tolower(tl), "_", tolower(ds))
  fact(nm, f_sig(loop_s(tl, ds), 2), loop_s(tl, ds), "raw-schedule/loop_timing.csv: seconds for the full data set (extrapolated when not measured)")
  fact(paste0(nm, "_ms"), f_sig(1000 * loop_s(tl, ds) / loop_row(tl, ds)$n_profiles, 2), NA, "raw-schedule/loop_timing.csv: milliseconds per profile")
}
fact("ss_loop_any_extrapolated", if (any(!lt$measured[lt$n_profiles %in% c(ssr$n_profiles, sim_r$n_profiles)])) "some of the times were extrapolated from subsets of the profiles" else "all the times were measured on the full data sets", NA, "raw-schedule/loop_timing.csv")
.lt_ex <- lt[!lt$measured, ]
fact("ss_loop_extrap_what", if (nrow(.lt_ex) == 0) "none" else paste(paste(.lt_ex$tool, "for the", tolower(.lt_ex$dataset), "profiles"), collapse = " and "), NA, "raw-schedule/loop_timing.csv: times that were extrapolated")
.nc <- lt[lt$tool == "NonCompart" & lt$dataset == "Simulated", ]
.nc_full <- .nc[.nc$measured & .nc$n_profiles == max(.nc$n_profiles), ]; .nc_sub <- .nc[.nc$n_profiles == 1000, ]
stopifnot(nrow(.nc_full) == 1, nrow(.nc_sub) == 1)
.nc_nonlin <- .nc_full$seconds / (.nc_sub$seconds / 1000 * .nc_full$n_profiles)
fact("ss_loop_nc_nonlin", f_dec(.nc_nonlin, 1), .nc_nonlin, "raw-schedule/loop_timing.csv: measured NonCompart time for the full simulated set over the linear extrapolation from 1000 profiles")
fact("ss_loop_agree_max", f_sci(max(la$max_rel_diff), 1), max(la$max_rel_diff), "raw-schedule/loop_agreement.csv: largest relative difference of AUClast and Cmax from opnca on the largest subset, PKNCA and NonCompart")
fact("ss_loop_pknca_version", unique(lt$tool_version[lt$tool == "PKNCA"]), NA, "raw-schedule/loop_timing.csv")
fact("ss_loop_noncompart_version", unique(lt$tool_version[lt$tool == "NonCompart"]), NA, "raw-schedule/loop_timing.csv")
fact("ss_loop_fold_theoph", f_sig(loop_s("PKNCA", "Theoph") / ssr$seconds_median, 2), NA, "PKNCA full-set time over the opnca call, Theoph")
fact("ss_loop_fold_sim", f_sig(loop_s("PKNCA", "Simulated") / sim_r$seconds_median, 2), NA, "PKNCA full-set time over the opnca call, simulated")

# the same schedules through the same R interface with the profile-wise reference engine and as one call per
# profile (scripts/schedule_internal_comparator.R)
ic <- rd(file.path(V, "raw-schedule"), "internal_comparator.csv")
ica <- rd(file.path(V, "raw-schedule"), "internal_agreement.csv")
ic_s <- function(ds, cond) { x <- ic[ic$dataset == ds & ic$condition == cond, ]; x <- x[which.max(x$n_profiles), ]; stopifnot(x$measured); x$seconds }
for (ds in c("Theoph", "Simulated")) {
  k <- tolower(ds)
  fact(paste0("ic_tensor_", k), f_sig(ic_s(ds, "tensor"), 2), ic_s(ds, "tensor"), "raw-schedule/internal_comparator.csv: tensor engine, one call, seconds")
  fact(paste0("ic_blocked_", k), f_sig(ic_s(ds, "tensor:blocked"), 2), ic_s(ds, "tensor:blocked"), "raw-schedule/internal_comparator.csv: tensor engine with the blocked exposure layout, one call, seconds")
  claim(abs(ic_s(ds, "tensor:blocked") / ic_s(ds, "tensor") - 1) < 0.2, paste("the blocked layout takes about as long as the profile-major tensor engine in one call,", ds))
  fact(paste0("ic_ref_", k), f_sig(ic_s(ds, "reference:rolling"), 2), ic_s(ds, "reference:rolling"), "raw-schedule/internal_comparator.csv: reference engine (rolling), one call, seconds")
  fact(paste0("ic_refit_", k), f_sig(ic_s(ds, "reference:refit"), 2), ic_s(ds, "reference:refit"), "raw-schedule/internal_comparator.csv: reference engine (refit), one call, seconds")
  fact(paste0("ic_loop_", k), f_sig(ic_s(ds, "per-profile loop"), 2), ic_s(ds, "per-profile loop"), "raw-schedule/internal_comparator.csv: one call per profile, seconds (full data set, measured)")
  fact(paste0("ic_fold_", k), f_dec(ic_s(ds, "per-profile loop") / ic_s(ds, "tensor"), 0), NA, "raw-schedule/internal_comparator.csv: per-profile loop over the one tensor call")
  claim(abs(ic_s(ds, "reference:rolling") / ic_s(ds, "tensor") - 1) < 0.2, paste("the reference engine takes about as long as the tensor engine in one call,", ds))
  claim(ic_s(ds, "per-profile loop") > 5 * ic_s(ds, "tensor"), paste("a call per profile takes several times as long as one call,", ds))
}
fact("ic_agree_max", f_sci(max(ica$max_rel_diff), 1), max(ica$max_rel_diff), "raw-schedule/internal_agreement.csv: largest relative difference between the reference and tensor results over all quantities")
claim(all(ica$share_same_status == 1), "the reference and tensor engines report the same status for every result")

source("scripts/facts_extra.R", local = TRUE)     # machine-learning experiment and the search for a benefit

# ---------------------------------------------------------------- audit trail
facts_table <- data.frame(name = names(fct), text = unlist(fct), source = unlist(fx_src), stringsAsFactors = FALSE)
write.csv(facts_table, file.path("OUTPUTS", "facts.csv"), row.names = FALSE)
