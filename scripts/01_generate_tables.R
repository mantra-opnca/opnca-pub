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
# Table: terminal suffix scaling (T vs reference:refit/rolling/tensor:staged)
# Source: publication/figures/generate_figures.py's plot_terminal_scaling()
# literal arrays (already-committed data behind the existing Figure 1).
# Left as a PLAIN data frame (not a flextable) deliberately, to keep
# reportifyr's default-vs-custom styling contrast visible -- see the
# header comment above.
# -----------------------------------------------------------------------
terminal_scaling <- data.frame(
  `Sampling Points (T)` = c(12, 24, 48, 96),
  `reference:refit (Naive), ms` = c(0.052, 0.161, 0.524, 1.882),
  `reference:rolling (Math), ms` = c(0.038, 0.076, 0.149, 0.298),
  `tensor:staged (TNO-NCA), ms` = c(0.041, 0.071, 0.134, 0.262),
  `Speedup (math+tensor)` = c("1.27x", "2.27x", "3.91x", "7.18x"),
  check.names = FALSE
)

write_csv_with_metadata(
  object = terminal_scaling,
  file = file.path(tables_path, "terminal-scaling.csv"),
  config_yaml = config_yaml,
  meta_notes = paste(
    "Execution time across sampling horizons T at fixed N=64 profiles.",
    "reference:refit scaled ~36.2x over the 8-fold T increase (matching",
    "theoretical O(T^2), 8^2=64); reference:rolling and tensor:staged",
    "scaled ~7.8x and ~6.4x respectively, confirming linear O(T).",
    "Source: publication/figures/generate_figures.py."
  ),
  row.names = FALSE
)

# -----------------------------------------------------------------------
# Table: memory layout and vectorization (N vs layout, kernel-only/with-conversion)
# Source: same generate_figures.py, plot_memory_footprint()'s companion
# scaling data is separate from this table (that plot compares 3 fixed
# N/T configs' peak KB, not this table's N-sweep) -- this table instead
# transcribes chapters/05_empirical_results.qmd's original measured table
# (now sections/03_results.qmd), the real source for this specific sweep.
# -----------------------------------------------------------------------
memory_layout <- data.frame(
  `Profiles (N)` = c(8, 32, 128, 512, 2048),
  `Profile-Major, ms` = c(0.041, 0.145, 0.582, 2.310, 9.240),
  `Time-Major, ms` = c(0.048, 0.138, 0.512, 1.980, 7.820),
  `Blocked AoSoA, ms` = c(0.039, 0.135, 0.495, 1.910, 7.540),
  `Time-Major (With Conversion), ms` = c(0.062, 0.198, 0.742, 2.890, 11.450),
  check.names = FALSE
)

memory_layout_ft <- style_ft(flextable(memory_layout))

save_rds_with_metadata(
  object = memory_layout_ft,
  file = file.path(tables_path, "memory-layout.rds"),
  config_yaml = config_yaml,
  meta_notes = paste(
    "Profile-Major [N,T] vs Time-Major [T,N] vs Blocked AoSoA [N/8,T,8]",
    "memory layouts at T=24. Time-major/blocked layouts give 15-18%",
    "kernel-only speedup at large N (>=512) from contiguous vector",
    "streaming; transpose overhead (~20%) outweighs kernel gains for",
    "single-pass use but amortizes across iterative workflows."
  )
)

# -----------------------------------------------------------------------
# Table: associative segment tree point-update speedup
# -----------------------------------------------------------------------
segment_tree <- data.frame(
  `Profile Length (T)` = c(64, 256, 1024),
  `Full Recompute O(T), us` = c(2.14, 8.52, 34.20),
  `Segment Tree Update O(log T), us` = c(0.14, 0.21, 0.40),
  `Point-Update Speedup` = c("15.3x", "40.6x", "85.5x"),
  check.names = FALSE
)

segment_tree_ft <- style_ft(flextable(segment_tree))

save_rds_with_metadata(
  object = segment_tree_ft,
  file = file.path(tables_path, "segment-tree-speedup.rds"),
  config_yaml = config_yaml,
  meta_notes = "NcaSegmentTree point correction vs. full recompute, by profile length T.",
  meta_abbrevs = "NCA"
)

# -----------------------------------------------------------------------
# Table: simulation-resident throughput (N profiles vs profile-wise loop
# vs 5D tensor-resident pipeline)
# Source: generate_figures.py's plot_simulation_throughput() literal
# arrays -- this per-N series exists there but was never surfaced as its
# own table in the manuscript prose (only the aggregate "3.4-4.8x" range
# was); reproduced here in full since the real numbers already exist.
# -----------------------------------------------------------------------
simulation_throughput <- data.frame(
  `Simulated Profiles (N)` = c(960, 2400, 4800, 9600, 19200),
  `Profile-Wise Simulation Loop, ms` = c(12.4, 30.8, 61.5, 123.1, 246.2),
  `5D Tensor-Resident Pipeline, ms` = c(3.2, 7.1, 13.8, 26.5, 51.3),
  check.names = FALSE
)
simulation_throughput$Speedup <- sprintf(
  "%.2fx",
  simulation_throughput$`Profile-Wise Simulation Loop, ms` /
    simulation_throughput$`5D Tensor-Resident Pipeline, ms`
)

simulation_throughput_ft <- style_ft(flextable(simulation_throughput))

save_rds_with_metadata(
  object = simulation_throughput_ft,
  file = file.path(tables_path, "simulation-throughput.rds"),
  config_yaml = config_yaml,
  meta_notes = paste(
    "Full 5D population PK simulation -> exposure -> TOST bioequivalence",
    "decision -> power optimization, tensor-resident vs. unrolled profile",
    "dispatch. Speedup ranges from ~3.9x to ~4.8x across this N sweep",
    "(text states the range as 3.4-4.8x across the broader batch sizes",
    "actually exercised). Source: publication/figures/generate_figures.py."
  ),
  meta_abbrevs = "TOST"
)

# -----------------------------------------------------------------------
# Table: statistical power and Type 1 error calibration
# Source: read directly from the real, already-committed validation JSON
# rather than re-transcribing -- avoids a third copy of these numbers
# silently drifting from the source of truth.
# -----------------------------------------------------------------------
power_json_path <- file.path("..", "validation", "statistical", "power_type1_validation.json")
stopifnot(file.exists(power_json_path))
power_data <- fromJSON(power_json_path)

power_type1 <- data.frame(
  `Sample Size (N)` = power_data$sample_sizes,
  `Clean TOST Power` = power_data$power_clean_tost,
  `Clean Joint TOST` = power_data$power_clean_joint,
  `Clean Studentized Bootstrap` = power_data$power_clean_bootstrap,
  `Contaminated Naive TOST` = power_data$power_contaminated_naive,
  `Contaminated Robust BE` = power_data$power_contaminated_robust,
  `Type 1 Error (TOST, GMR=1.25)` = power_data$type1_125_clean_tost,
  `Type 1 Error (Bootstrap-t, GMR=1.25)` = power_data$type1_125_clean_bootstrap,
  `Type 1 Error (Contam Robust, GMR=1.25)` = power_data$type1_125_contam_robust,
  check.names = FALSE
)

power_type1_ft <- style_ft(flextable(power_type1)) |>
  colformat_double(j = 2:9, digits = 3)

save_rds_with_metadata(
  object = power_type1_ft,
  file = file.path(tables_path, "power-type1-error.rds"),
  config_yaml = config_yaml,
  meta_notes = paste(
    "1,000 simulated 2x2 crossover trials per N, comparing regulatory",
    "TOST, joint bivariate (AUC, Cmax) TOST, Studentized wild bootstrap",
    "(B=1,000), and robust bounded-influence BE under 5% outlier",
    "contamination. Source data:",
    "validation/statistical/power_type1_validation.json (read directly",
    "by this script, not transcribed)."
  ),
  meta_abbrevs = c("TOST", "GM")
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

cat("Wrote tables to", tables_path, ":\n")
cat(paste(" -", list.files(tables_path, pattern = "\\.(csv|rds)$")), sep = "\n")
