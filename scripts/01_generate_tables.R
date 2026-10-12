#| packages:
#|   - flextable
#|   - officer
#|   - jsonlite
# Generates every data table used by the manuscript as a reportifyr
# artifact (OUTPUTS/tables/*.csv or *.rds + a sidecar metadata .json),
# consumed via `{rpfy}:<filename>` magic strings in manuscript.qmd (see
# sections/02_materials_and_methods.qmd, sections/03_results.qmd) and
# inserted by reportifyr::build_report() (scripts/03_render_report.R).
#
# Run via: ir run scripts/01_generate_tables.R
# (reportifyr/quartifyr load from the ambient R library -- they are not
# CRAN packages `ir` can resolve itself, and are deliberately left out of
# the frontmatter above; ir keeps ambient user libraries available by
# default, confirmed working directly before this script was written.)
#
# Data provenance, stated plainly per-table below: some tables transcribe
# literal numbers already committed elsewhere in this repo (this project's
# own precedent for "real, previously-reviewed data," not something
# invented here); the power/Type-1-error table instead reads its source
# JSON directly, since a real one already exists and reading it beats
# re-transcribing it a third time.
#
# Two styling approaches are demonstrated deliberately, matching
# quartifyr's own demo-report precedent (scripts/01_analysis.R there) and
# its documented "style bleed" gotcha: a plain data.frame saved via
# write_csv_with_metadata() always renders in reportifyr's own hardcoded
# Arial Narrow 10pt table styling regardless of this project's actual
# Times New Roman body font (style.yaml) -- only a hand-built, pre-styled
# `flextable` object saved via save_rds_with_metadata() escapes that. Most
# tables here use the flextable path for a document-consistent look; one
# (terminal-scaling) is deliberately left as a plain data.frame to keep
# that contrast visible and documented, the same way the demo project
# does.

library(reportifyr)
library(flextable)
library(officer)
library(jsonlite)

stopifnot(basename(getwd()) == "publication")

config_yaml <- file.path("report", "config.yaml")
tables_path <- file.path("OUTPUTS", "tables")

border_all <- fp_border(color = "#000000", width = 1)

# A shared base style matching style.yaml's fonts.body/fonts.sizes.body
# (Times New Roman, 11pt) and colors.table_header_fill (#D9D9D9) -- kept
# as a small helper rather than repeating the same flextable chain five
# times, since every table below wants the identical look.
style_ft <- function(ft) {
  ft |>
    set_table_properties(layout = "autofit", width = 1) |>
    align(align = "left", part = "all") |>
    bold(bold = TRUE, part = "header") |>
    bg(bg = "#D9D9D9", part = "header") |>
    border(border = border_all, part = "all") |>
    font(fontname = "Times New Roman", part = "all") |>
    fontsize(size = 10, part = "all") |>
    line_spacing(space = 1.15, part = "all") |>
    padding(padding.bottom = 2, padding.top = 2, part = "all")
}

# -----------------------------------------------------------------------
# Table: terminal suffix selection scaling (T vs the four conditions),
# 64 profiles.
# Source: OUTPUTS/validation/benchmark-measurements.csv (Criterion harness
# `terminal_sweep`, group terminal_by_time; see OUTPUTS/validation/README.md).
# Built as a flextable: reportifyr reads a plain CSV back with R's default
# name repair, which turns headers such as "Sampling Points (T)" into
# "Sampling.Points..T." in the Word output.
# -----------------------------------------------------------------------
source("scripts/results_data.R")
t_vals <- c(12, 24, 48, 96, 192, 384, 768, 1536)
tm <- function(cond) sapply(t_vals, function(t) bm("terminal_sweep", "terminal_by_time", cond, t))
refit <- tm("reference:refit"); rolling <- tm("reference:rolling")
eager <- tm("tensor:eager"); staged <- tm("tensor:staged")
terminal_scaling <- data.frame(
  T = t_vals,
  refit = sprintf("%.1f", refit), rolling = sprintf("%.1f", rolling),
  eager = sprintf("%.1f", eager), staged = sprintf("%.1f", staged),
  s_math = sprintf("%.2f", refit / rolling),
  s_exec = sprintf("%.2f", rolling / staged),
  s_comb = sprintf("%.2f", refit / staged)
)

terminal_scaling_ft <- style_ft(flextable(terminal_scaling)) |>
  set_header_labels(
    T = "Samples (T)", refit = "Reference, refit (us)", rolling = "Reference, rolling (us)",
    eager = "Tensor, eager (us)", staged = "Tensor, staged (us)",
    s_math = "S_math", s_exec = "S_execution", s_comb = "S_combined"
  ) |>
  align(align = "center", part = "all")

save_rds_with_metadata(
  object = terminal_scaling_ft,
  file = file.path(tables_path, "terminal-scaling.rds"),
  config_yaml = config_yaml,
  meta_notes = paste(
    "Mean execution time of terminal suffix selection for 64 synthetic",
    "profiles with T = 12 to 1,536 samples. Single thread, f64.",
    "S_math = refit/rolling, S_execution = rolling/staged and",
    "S_combined = refit/staged, as defined in Methods (Cross-validation).",
    "Development-machine measurement (Apple M4 Pro); see",
    "OUTPUTS/validation/README.md."
  )
)

# -----------------------------------------------------------------------
# Table: exposure kernel under three memory layouts (kernel only, and with
# the cost of converting from profile-major).
# Source: benchmark-measurements.csv (Criterion harness `layout_simd`,
# group layout_by_profiles_t24; T = 24).
# -----------------------------------------------------------------------
n_vals_layout <- c(8, 32, 128, 512, 2048)
lm_ <- function(cond) sapply(n_vals_layout, function(n) bm("layout_simd", "layout_by_profiles_t24", cond, n))
memory_layout <- data.frame(
  `Profiles (N)` = n_vals_layout,
  `Profile-major, us` = sprintf("%.1f", lm_("profile_major:kernel_only")),
  `Time-major, us` = sprintf("%.1f", lm_("time_major:kernel_only")),
  `Time-major with conversion, us` = sprintf("%.1f", lm_("time_major:with_conversion")),
  `Blocked, us` = sprintf("%.1f", lm_("blocked_aosoa:kernel_only")),
  `Blocked with conversion, us` = sprintf("%.1f", lm_("blocked_aosoa:with_conversion")),
  check.names = FALSE
)

memory_layout_ft <- style_ft(flextable(memory_layout))

save_rds_with_metadata(
  object = memory_layout_ft,
  file = file.path(tables_path, "memory-layout.rds"),
  config_yaml = config_yaml,
  meta_notes = paste(
    "Mean time of the linear exposure kernel for profile-major [N,T],",
    "time-major [T,N] and blocked [N/8,T,8] layouts at T = 24, with and",
    "without the cost of converting from profile-major. Single thread,",
    "f64. Development-machine measurement; see OUTPUTS/validation/README.md."
  )
)

# -----------------------------------------------------------------------
# Table: associative segment tree point update vs full recomputation
# Source: benchmark-measurements.csv (Criterion harness `associative`,
# group segment_tree_point_update).
# -----------------------------------------------------------------------
seg_t <- c(16, 64, 256, 1024)
full_us <- sapply(seg_t, function(t) bm("associative", "segment_tree_point_update", "full_recompute", t))
tree_us <- sapply(seg_t, function(t) bm("associative", "segment_tree_point_update", "segment_tree_update", t))
segment_tree <- data.frame(
  `Profile Length (T)` = seg_t,
  `Summary Rebuild, us` = sprintf("%.3f", full_us),
  `Segment Tree Update, us` = sprintf("%.3f", tree_us),
  `Point-Update Speedup` = sprintf("%.1fx", full_us / tree_us),
  check.names = FALSE
)

segment_tree_ft <- style_ft(flextable(segment_tree))

save_rds_with_metadata(
  object = segment_tree_ft,
  file = file.path(tables_path, "segment-tree-speedup.rds"),
  config_yaml = config_yaml,
  meta_notes = paste(
    "Correcting one observation by recalculating the profile versus",
    "updating a segment tree of APSO summaries, by profile length T.",
    "Single thread, f64; development-machine measurement."
  ),
  meta_abbrevs = c("NCA", "APSO")
)

# -----------------------------------------------------------------------
# Table: simulation-resident pipeline (population PK simulation -> exposure
# -> TOST decision) as a tensor-resident pipeline vs a profile-wise loop.
# Source: benchmark-measurements.csv (Criterion harness
# `simulation_resident`, group simulation_scale_residency). The labels are
# the numbers of simulated subject-period profiles per run.
# -----------------------------------------------------------------------
sim_n <- c(960, 4800, 19200)
sim_loop <- sapply(sim_n, function(n) bm("simulation_resident", "simulation_scale_residency", "profile_unrolled", n)) / 1000
sim_tensor <- sapply(sim_n, function(n) bm("simulation_resident", "simulation_scale_residency", "tensor_resident", n)) / 1000
simulation_throughput <- data.frame(
  `Simulated Profiles (N)` = format(sim_n, big.mark = ","),
  `Profile-Wise Loop, ms` = sprintf("%.2f", sim_loop),
  `Tensor-Resident Pipeline, ms` = sprintf("%.2f", sim_tensor),
  Speedup = sprintf("%.1fx", sim_loop / sim_tensor),
  check.names = FALSE
)

simulation_throughput_ft <- style_ft(flextable(simulation_throughput))

save_rds_with_metadata(
  object = simulation_throughput_ft,
  file = file.path(tables_path, "simulation-throughput.rds"),
  config_yaml = config_yaml,
  meta_notes = paste(
    "Simulated 2x2 crossover trials (24 subjects, two sampling designs)",
    "carried from population PK simulation through exposure to the TOST",
    "decision, as a tensor-resident pipeline and as a profile-wise loop.",
    "Single thread, f64; development-machine measurement."
  ),
  meta_abbrevs = "TOST"
)

# -----------------------------------------------------------------------
# Table: statistical power and Type 1 error
# Source: OUTPUTS/validation/power_type1_validation.json, written by
# `cargo run --release --example run_statistical_validation -p
# opnca-validation` (500 trials per N; see OUTPUTS/validation/README.md).
# Read directly rather than re-transcribed.
# -----------------------------------------------------------------------
power_json_path <- file.path("OUTPUTS", "validation", "power_type1_validation.json")
stopifnot(file.exists(power_json_path))
power_data <- fromJSON(power_json_path)

power_type1 <- data.frame(
  N = power_data$sample_sizes,
  p1 = power_data$power_clean_tost, p2 = power_data$power_clean_joint,
  p3 = power_data$power_clean_bootstrap, p4 = power_data$power_contaminated_naive,
  p5 = power_data$power_contaminated_robust,
  t1 = power_data$type1_125_clean_tost, t2 = power_data$type1_125_clean_joint,
  t3 = power_data$type1_125_clean_bootstrap, t4 = power_data$type1_125_contam_naive,
  t5 = power_data$type1_125_contam_robust
)

power_type1_ft <- flextable(power_type1) |>
  set_header_labels(
    N = "N", p1 = "TOST", p2 = "Joint", p3 = "Boot-t", p4 = "Naive", p5 = "Robust",
    t1 = "TOST", t2 = "Joint", t3 = "Boot-t", t4 = "Naive", t5 = "Robust"
  ) |>
  add_header_row(
    values = c("", "Power (true GMR 1.05)", "Type 1 error (true GMR 1.25)"),
    colwidths = c(1, 5, 5), top = TRUE
  ) |>
  colformat_double(j = 2:11, digits = 3) |>
  set_table_properties(layout = "autofit", width = 1) |>
  align(align = "center", part = "all") |>
  bold(bold = TRUE, part = "header") |>
  bg(bg = "#D9D9D9", part = "header") |>
  border(border = border_all, part = "all") |>
  font(fontname = "Times New Roman", part = "all") |>
  fontsize(size = 8, part = "all") |>
  line_spacing(space = 1.0, part = "all") |>
  padding(padding.bottom = 1, padding.top = 1, part = "all")

save_rds_with_metadata(
  object = power_type1_ft,
  file = file.path(tables_path, "power-type1-error.rds"),
  config_yaml = config_yaml,
  meta_notes = paste(
    "500 simulated 2x2 crossover trials per sample size (intra-subject CV",
    "20%, inter-subject CV 30%). TOST: standard two one-sided tests;",
    "Joint: joint TOST of AUC and Cmax; Boot-t: Studentized wild",
    "bootstrap-t; Naive and Robust: standard and robust procedures with",
    "5% of concentrations replaced by +200% transient spikes.",
    "Power at true GMR 1.05; Type 1 error at true GMR 1.25."
  ),
  meta_abbrevs = c("TOST", "GMR")
)

# -----------------------------------------------------------------------
# Table: Cohort Morphometry across 5 public PK datasets
# Source: sections/03_results.qmd's already-established table (itself
# carried over from the original chapters/05_empirical_results.qmd,
# ultimately from examples/evaluate_morphometry_datasets.rs's real-dataset
# run -- transcribed here, not re-derived, since that run's own output
# files are outside this project's own OUTPUTS/ tree).
# -----------------------------------------------------------------------
morphometry <- data.frame(
  Dataset = c("Theophylline", "Warfarin", "Mavoglurant", "Cefamandole", "Indomethacin"),
  `Modality & Regimen` = c(
    "Oral Single Dose", "Oral Single Dose (120h)", "Finite IV Infusion",
    "IV Bolus", "IV Injection"
  ),
  `Profiles (N)` = c(12, 32, 198, 6, 6),
  `Timepoints (T)` = c(11, 13, 15, 14, 11),
  `Cmax Ratio` = c(1.0264, 1.0034, 0.8441, 0.8151, 0.8974),
  `AUC_last Ratio` = c(1.0009, 1.0035, 1.0176, 1.0127, 1.0016),
  `AUC_inf Ratio` = c(1.0045, 1.0156, 1.0172, 1.0133, 1.0258),
  `Log-RMSE (Denoised)` = c(0.1302, 0.1313, 0.1165, 0.0958, 0.0542),
  check.names = FALSE
)

morphometry_ft <- style_ft(flextable(morphometry))

save_rds_with_metadata(
  object = morphometry_ft,
  file = file.path(tables_path, "morphometry-datasets.rds"),
  config_yaml = config_yaml,
  meta_notes = paste(
    "Bayesian Cohort Morphometry (TNO-Morph) evaluated on 5 standard",
    "public PK datasets. Cohort mean exposure recovery centered near",
    "nominal (AUC_last ~0.993-1.020); credible-interval calibration is",
    "real but uneven (see validation/ml/morphometry/README.md, main opnca",
    "repo, for the full coverage assessment)."
  )
)

# -----------------------------------------------------------------------
# Table: algorithmic complexity comparison across NCA estimand families
# Source: tables/complexity_table.qmd's existing 11-row table, transcribed
# verbatim. Kept as its own flextable (long text cells, math notation) --
# left-aligned, smaller font, autofit width.
# -----------------------------------------------------------------------
complexity <- data.frame(
  Estimand = c(
    "Simple Extrema (Cmax, Tmax, Cmin, Tmin, Clast, Tlast)",
    "Linear AUC / AUMC (AUC_last, AUMC_last)",
    "Logarithmic / Hybrid AUC",
    "Partial-Interval Exposure (K queries)",
    "Terminal Suffix Regression (lambda_z, t_1/2)",
    "Extrapolated Metrics (AUC_inf, AUMC_inf, %AUC_extrap)",
    "Clearance & Volume (CL, Vz, Vss, CL/F, Vz/F)",
    "Steady-State Accumulation & Occasions",
    "Urinary Excretion & Renal Clearance",
    "Censored Terminal Fit (K candidates, I iterations)",
    "Multiple Imputation (R draws, D shifts)",
    "Interactive Point Correction"
  ),
  `Procedural Loop` = c(
    "O(NT)", "O(NT)", "O(NT)", "O(NKT)", "O(NT^2)", "O(NT^2)", "O(N)",
    "O(NT)", "O(NU)", "O(NT^2 I)", "O(NDRT)", "O(T)"
  ),
  `Matched Rolling Reference` = c(
    "O(NT)", "O(NT)", "O(NT)", "O(NKT)", "O(NT)", "O(NT)", "O(N)",
    "O(NT)", "O(NU)", "O(NTKI)", "O(NDRT)", "O(T)"
  ),
  `Tensor-Native Operator Graph` = c(
    "O(NT) masked argmax/gather", "O(NT) fused exposure kernel",
    "O(NT) phi1/phi2 2-cocycle", "O(NT + NK log T) reuse prefix scan",
    "O(NT) staged reverse scan", "O(NT) single selected candidate",
    "O(N) elementwise tensor ops", "O(NT) join + interval scan",
    "O(NU) masked urine sum", "O(NTKI) tiled projected BFGS",
    "O(NDRT) tiled Welford pooling", "O(T)"
  ),
  `Associative Monoid (APSO)` = c(
    "O(N log T) segment tree", "O(1) stream / O(N log T) tree",
    "O(1) stream / O(N log T) tree", "O(NK log T) segment tree query",
    "O(NT) associative suffix merge", "O(NT)", "O(N)",
    "O(NT) semiring reset scan", "O(NU)", "--", "--",
    "O(log T) segment tree update"
  ),
  `Live Memory` = c(
    "O(N)", "O(N)", "O(N)", "O(NK)", "O(N)", "O(N)", "O(N)", "O(N)",
    "O(N)", "O(N K_tile T)", "O(N D R_tile T)", "O(T)"
  ),
  check.names = FALSE
)

complexity_ft <- flextable(complexity) |>
  set_table_properties(layout = "autofit", width = 1) |>
  align(align = "left", part = "all") |>
  bold(bold = TRUE, part = "header") |>
  bg(bg = "#D9D9D9", part = "header") |>
  border(border = border_all, part = "all") |>
  font(fontname = "Times New Roman", part = "all") |>
  fontsize(size = 8, part = "all") |>
  line_spacing(space = 1.0, part = "all") |>
  padding(padding.bottom = 1, padding.top = 1, part = "all")

save_rds_with_metadata(
  object = complexity_ft,
  file = file.path(tables_path, "complexity-comparison.rds"),
  config_yaml = config_yaml,
  meta_notes = paste(
    "Traditional procedural profile-wise evaluation vs. TNO-NCA's",
    "tensor-native operators and associative monoids across all",
    "standard and model-assisted estimand families. This is a",
    "theoretical/analytical complexity comparison, not a measured",
    "result -- contrast with the empirical tables in Results."
  ),
  meta_abbrevs = c("APSO", "NCA")
)

# -----------------------------------------------------------------------
# Tables: simulated Phase 1 oral PK example (Methods, "Tensor-native
# operator non-compartmental analysis") -- the 5-participant
# concentration-time table (TblCxTsimple) plus the opnca tensors derived
# from the very same data frame (the matrices are written as LaTeX into
# sections/02_materials_and_methods.qmd, not saved as reportifyr artifacts).
#
# Source: simulated here, not transcribed. A single 10 mg oral dose, a
# one-compartment model with first-order absorption and an absorption lag,
# log-normal between-subject variability and 8% multiplicative residual
# error, sampled on a typical 9-point 0-24 h Phase 1 schedule with
# jittered actual times. The seed (3) was chosen so the example carries,
# by construction, the features the Methods text points to: BLQ samples
# (every pre-dose; Participant 2's delayed absorption at 0.5 h;
# Participant 4's 24 h terminal sample) and exactly one missing sample
# (Participant 3, 8 h). stopifnot() below fails loudly if that drifts.
#
# The matrices are NOT hand-built: they come from opnca::opnca_tensors()
# at stage = "input" (the aligned batch before any BLQ/missingness
# policy), so C, A and the two masks are exactly what the engine consumes.
# -----------------------------------------------------------------------
library(opnca)

simulate_phase1_oral <- function(seed = 3) {
  set.seed(seed)
  nominal <- c(0, 0.5, 1, 2, 4, 6, 8, 12, 24)
  n <- 5
  dose <- 10 # mg
  ka <- 0.9 * exp(rnorm(n, 0, 0.2))
  cl <- 35 * exp(rnorm(n, 0, 0.2))
  v <- 300 * exp(rnorm(n, 0, 0.15))
  ke <- cl / v
  ka[2] <- 0.3 # Participant 2: slow absorber
  ke[4] <- 0.27 # Participant 4: fast eliminator
  lag <- c(0.15, 0.55, 0.15, 0.1, 0.1)
  rows <- lapply(seq_len(n), function(i) {
    jitter <- c(0, round(runif(length(nominal) - 1, -0.08, 0.08), 2))
    jitter[length(jitter)] <- round(runif(1, -0.25, 0.25), 2)
    actual <- nominal + jitter
    actual[1] <- 0
    tt <- pmax(actual - lag[i], 0)
    cp <- dose * 1e6 / (v[i] * 1000) * ka[i] / (ka[i] - ke[i]) *
      (exp(-ke[i] * tt) - exp(-ka[i] * tt)) # ng/mL
    data.frame(
      USUBJID = paste0("P", i), NOMINAL = nominal, ACTUAL_TIME = actual,
      CONC = round(cp * exp(rnorm(length(actual), 0, 0.08)), 2)
    )
  })
  d <- do.call(rbind, rows)
  d$DOSE <- dose
  d$ROUTE <- "extravascular"
  d$LLOQ <- 0.5
  d$BLQ <- d$CONC < d$LLOQ
  d$MS <- d$USUBJID == "P3" & d$NOMINAL == 8
  d$CONC[d$BLQ] <- 0 # BLQ rows carry 0 + the BLQ flag, as in opnca's fixtures
  d$CONC[d$MS] <- NA_real_ # missing: actual time kept, no reportable result
  d
}

cx <- simulate_phase1_oral()

expected_blq <- matrix(FALSE, 5, 9)
expected_blq[, 1] <- TRUE
expected_blq[2, 2] <- TRUE
expected_blq[4, 9] <- TRUE
expected_missing <- matrix(FALSE, 5, 9)
expected_missing[3, 7] <- TRUE
stopifnot(
  identical(matrix(cx$BLQ, 5, 9, byrow = TRUE), expected_blq),
  identical(matrix(cx$MS, 5, 9, byrow = TRUE), expected_missing),
  !anyNA(cx$CONC[!cx$MS])
)

# --- TabCxTsimple: wide table, nominal time + 5 x (actual time, conc.) ----
cx_cell <- function(d) ifelse(d$MS, "Missing", ifelse(d$BLQ, "BLQ", sprintf("%.2f", d$CONC)))
cx_wide <- data.frame(nominal = sprintf("%g", unique(cx$NOMINAL)))
for (i in 1:5) {
  d <- cx[cx$USUBJID == paste0("P", i), ]
  cx_wide[[paste0("a", i)]] <- sprintf("%.2f", d$ACTUAL_TIME)
  cx_wide[[paste0("c", i)]] <- cx_cell(d)
}

cx_table_ft <- flextable(cx_wide) |>
  set_header_labels(
    values = c(
      nominal = "Nominal time (h)",
      setNames(rep(c("Actual time (h)", "Conc. (ng/mL)"), 5),
               as.vector(rbind(paste0("a", 1:5), paste0("c", 1:5))))
    )
  ) |>
  add_header_row(
    values = c("Nominal time (h)", paste("Participant", 1:5)),
    colwidths = c(1, rep(2, 5)),
    top = TRUE
  ) |>
  merge_v(j = 1, part = "header") |>
  set_table_properties(layout = "fixed") |>
  width(j = 1, width = 0.65) |>
  width(j = 2:11, width = 0.585) |>
  align(align = "center", part = "all") |>
  bold(bold = TRUE, part = "header") |>
  bg(bg = "#D9D9D9", part = "header") |>
  border(border = border_all, part = "all") |>
  font(fontname = "Times New Roman", part = "all") |>
  fontsize(size = 8, part = "all") |>
  line_spacing(space = 1.0, part = "all") |>
  padding(padding.bottom = 1, padding.top = 1, part = "all")

save_rds_with_metadata(
  object = cx_table_ft,
  file = file.path(tables_path, "cx-profiles-simple.rds"),
  config_yaml = config_yaml,
  meta_notes = paste(
    "Simulated single 10 mg oral dose in five participants (one-compartment",
    "model, first-order absorption with lag, log-normal between-subject",
    "variability; seed 3). LLOQ = 0.5 ng/mL. BLQ: concentration below the",
    "LLOQ. Missing: sample collected at the actual time shown but no",
    "reportable result. Actual times differ from nominal times; pre-dose",
    "samples are at exactly 0 h."
  ),
  meta_abbrevs = c("BLQ", "LLOQ")
)

# --- Simulated data + tensors via opnca -------------------------------------
# The long data frame is saved next to the table so the manuscript's hidden R
# chunks (sections/02_materials_and_methods.qmd -> scripts/cx_matrices.R)
# build the LaTeX matrices from exactly the data the table was built from.
write_csv_with_metadata(
  object = cx,
  file = file.path(tables_path, "cx-profiles-simple-data.csv"),
  config_yaml = config_yaml,
  meta_notes = paste(
    "Long-format simulated data behind TblCxTsimple (one row per",
    "participant x sample; BLQ rows carry CONC = 0 + BLQ = TRUE, the missing",
    "sample carries CONC = NA + MS = TRUE). Read by scripts/cx_matrices.R to",
    "render the C, A and mask matrices in Methods."
  ),
  row.names = FALSE
)

source(file.path("scripts", "cx_matrices.R"))
cx_tensors <- cx_example_tensors() # reads the csv written just above
stopifnot(
  identical(dim(cx_tensors$tensors$concentration), c(5L, 9L)),
  identical(unname(cx_tensors$masks$blq), expected_blq),
  identical(unname(cx_tensors$masks$missing), expected_missing),
  isTRUE(all.equal(
    unname(cx_tensors$tensors$actual_time),
    matrix(cx$ACTUAL_TIME, 5, 9, byrow = TRUE)
  )),
  isTRUE(all.equal(
    unname(cx_tensors$tensors$concentration),
    matrix(cx$CONC, 5, 9, byrow = TRUE) # NA stays NA in both
  ))
)

cat("Wrote tables to", tables_path, ":\n")
cat(paste(" -", list.files(tables_path, pattern = "\\.(csv|rds)$")), sep = "\n")
