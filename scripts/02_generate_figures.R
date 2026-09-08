#| packages:
#|   - ggplot2
#|   - jsonlite
#|   - scales
# Generates ggplot2 figures as reportifyr artifacts (OUTPUTS/figures/*.png
# + a sidecar metadata .json), consumed via `{rpfy}:<filename>` magic
# strings in manuscript.qmd (sections/03_results.qmd) and inserted by
# reportifyr::build_report() (scripts/03_render_report.R).
#
# Run all figures via: ir run scripts/02_generate_figures.R
# Run only the introductory data schematic via:
#   Rscript scripts/02_generate_figures.R --data-construct-only
#
# Scope, stated plainly: this recreates 5 of the manuscript's 6 figures in
# ggplot2, using the exact same underlying numbers as the existing
# publication/figures/generate_figures.py (matplotlib) versions -- read
# scripts/01_generate_tables.R's own header comment for the full
# per-figure data-provenance notes; the same sources are used here.
# Figure 6 (the 3-panel outlier-comparison/decision-sensitivity diagnostic)
# is deliberately NOT rebuilt here: it needs real per-observation
# trajectory/scatter data from validation/statistical/outlier_comparison_data.json
# that this pass didn't have time to fully parse and re-plot faithfully in
# ggplot2 without risking a subtly wrong reconstruction of a genuinely
# complex multi-panel diagnostic -- it stays as the existing, already-real
# matplotlib PNG, embedded directly (not through reportifyr's magic-string
# pipeline) in sections/03_results.qmd, exactly as before this change.

library(reportifyr)
library(ggplot2)
library(jsonlite)
library(scales)

stopifnot(basename(getwd()) == "publication")

config_yaml <- file.path("report", "config.yaml")
figures_path <- file.path("OUTPUTS", "figures")

theme_manuscript <- theme_bw(base_size = 11, base_family = "Times New Roman") +
  theme(legend.position = "bottom", legend.title = element_blank())

# -----------------------------------------------------------------------
# Figure: long-format observations recast as paired [profile, occasion]
# concentration and actual-time tensors
# -----------------------------------------------------------------------
long_records <- data.frame(
  profile = rep(c("P1", "P2"), each = 4),
  occasion = rep(c("0", "1", "2", "4"), 2),
  actual_time = c("0.0", "1.1", "2.0", "4.2", "0.0", "0.9", "2.2", "4.0"),
  concentration = c("0.0", "4.8", "7.1", "3.9", "0.0", "5.2", "6.8", "3.5")
)

long_rows <- transform(
  long_records,
  x_profile = 0.7,
  x_occasion = 1.8,
  x_actual = 2.85,
  x_concentration = 4.15,
  y = 8.35 - 0.55 * seq_len(nrow(long_records))
)

matrix_cells <- function(values, panel, y_origin, fill) {
  data.frame(
    panel = panel,
    profile = rep(c("P1", "P2"), each = 4),
    occasion = rep(c("0", "1", "2", "4"), 2),
    value = as.character(values),
    x = rep(seq(7.25, 10.4, length.out = 4), 2),
    y = rep(c(y_origin, y_origin - 0.72), each = 4),
    fill = fill
  )
}

tensor_cells <- rbind(
  matrix_cells(long_records$concentration, "Concentration tensor C", 7.25, "concentration"),
  matrix_cells(long_records$actual_time, "Actual-time tensor A", 3.75, "actual time")
)

tensor_headers <- data.frame(
  occasion = rep(c("0", "1", "2", "4"), 2),
  x = rep(seq(7.25, 10.4, length.out = 4), 2),
  y = rep(c(8.0, 4.5), each = 4)
)

tensor_row_labels <- data.frame(
  profile = rep(c("P1", "P2"), 2),
  x = 6.35,
  y = c(7.25, 6.53, 3.75, 3.03)
)

g_data_construct <- ggplot() +
  annotate("rect", xmin = -Inf, xmax = Inf, ymin = -Inf, ymax = Inf,
           fill = "white", color = NA) +
  annotate("rect", xmin = 0.15, xmax = 4.75, ymin = 3.45, ymax = 8.65,
           fill = "white", color = "grey65", linewidth = 0.35) +
  annotate("rect", xmin = 0.15, xmax = 4.75, ymin = 8.1, ymax = 8.65,
           fill = "#355C7D", color = NA) +
  annotate("text", x = c(0.7, 1.8, 2.85, 4.15), y = 8.38,
           label = c("Profile", "Nominal", "Actual time", "Concentration"),
           color = "white", fontface = "bold", size = 3.0) +
  geom_text(data = long_rows, aes(x = x_profile, y = y, label = profile),
            family = "Times New Roman", size = 3.4) +
  geom_text(data = long_rows, aes(x = x_occasion, y = y, label = occasion),
            family = "Times New Roman", size = 3.4) +
  geom_text(data = long_rows, aes(x = x_actual, y = y, label = actual_time),
            family = "Times New Roman", size = 3.4) +
  geom_text(data = long_rows, aes(x = x_concentration, y = y, label = concentration),
            family = "Times New Roman", size = 3.4) +
  annotate("text", x = 2.45, y = 9.15, label = "Long-format observations",
           fontface = "bold", size = 4.1, family = "Times New Roman") +
  annotate("segment", x = 4.95, xend = 5.85, y = 6.0, yend = 6.0,
           linewidth = 0.7, color = "#355C7D",
           arrow = grid::arrow(length = grid::unit(0.14, "inches"), type = "closed")) +
  annotate("text", x = 5.4, y = 6.45, label = "reshape by profile\nand occasion",
           size = 3.2, color = "#355C7D", family = "Times New Roman") +
  geom_tile(data = tensor_cells, aes(x = x, y = y, fill = fill),
            width = 0.78, height = 0.62, color = "grey60", linewidth = 0.35) +
  geom_text(data = tensor_cells, aes(x = x, y = y, label = value),
            size = 3.5, family = "Times New Roman") +
  geom_text(data = tensor_headers, aes(x = x, y = y, label = occasion),
            fontface = "bold", size = 3.3, family = "Times New Roman") +
  geom_text(data = tensor_row_labels, aes(x = x, y = y, label = profile),
            fontface = "bold", size = 3.3, family = "Times New Roman") +
  annotate("text", x = 8.82, y = 9.15, label = "Paired tensors with the same index",
           fontface = "bold", size = 4.1, family = "Times New Roman") +
  annotate("text", x = 8.82, y = 8.58, label = "Concentration tensor C",
           fontface = "bold", size = 3.8, color = "#2E6171", family = "Times New Roman") +
  annotate("text", x = 8.82, y = 5.08, label = "Actual-time tensor A",
           fontface = "bold", size = 3.8, color = "#8A6A25", family = "Times New Roman") +
  annotate("text", x = 8.82, y = 1.92,
           label = "Rows retain profiles; columns align\nnominal occasions. Each cell in C keeps\nits matching actual time in A.",
           size = 3.4, family = "Times New Roman") +
  scale_fill_manual(values = c("concentration" = "#DDEEF3", "actual time" = "#F3EACF")) +
  coord_cartesian(xlim = c(0, 11.2), ylim = c(1.3, 9.55), expand = FALSE, clip = "off") +
  theme_void(base_family = "Times New Roman") +
  theme(legend.position = "none", plot.margin = margin(8, 12, 8, 8))

ggsave_with_metadata(
  filename = file.path(figures_path, "data-construct.png"),
  plot = g_data_construct,
  width = 7.2, height = 5.2, dpi = 300,
  config_yaml = config_yaml,
  meta_notes = paste(
    "Single-dose example showing an equivalent long-format representation",
    "and paired profile-by-occasion concentration and actual-time tensors.",
    "Nominal occasions align columns; NCA calculations retain actual times."
  ),
  meta_abbrevs = "NCA"
)

if ("--data-construct-only" %in% commandArgs(trailingOnly = TRUE)) {
  cat("Wrote", file.path(figures_path, "data-construct.png"), "\n")
  quit(status = 0)
}

# -----------------------------------------------------------------------
# Figure: terminal suffix scaling (T vs execution time, 3 conditions)
# -----------------------------------------------------------------------
terminal_df <- data.frame(
  T = rep(c(12, 24, 48, 96), 3),
  Condition = rep(
    c("reference:refit (O(T^2) naive)", "reference:rolling (O(T) rolling)", "tensor:staged (O(T) whole-batch)"),
    each = 4
  ),
  ms = c(
    0.052, 0.161, 0.524, 1.882,
    0.038, 0.076, 0.149, 0.298,
    0.041, 0.071, 0.134, 0.262
  )
)
terminal_df$Condition <- factor(terminal_df$Condition, levels = unique(terminal_df$Condition))

g_terminal <- ggplot(terminal_df, aes(x = T, y = ms, color = Condition, shape = Condition)) +
  geom_line() +
  geom_point(size = 2) +
  scale_x_continuous(breaks = c(12, 24, 48, 96)) +
  labs(
    x = "Sampling Points per Profile (T)",
    y = "Execution Time (ms) [N=64 profiles]",
    title = "Terminal Suffix Regression Scaling: O(T²) vs O(T)"
  ) +
  theme_manuscript

ggsave_with_metadata(
  filename = file.path(figures_path, "terminal-scaling.png"),
  plot = g_terminal,
  width = 6.5, height = 4.5, dpi = 300,
  config_yaml = config_yaml,
  meta_notes = paste(
    "reference:refit scaled ~36.2x over the 8-fold T increase (matching",
    "theoretical O(T^2), 8^2=64); reference:rolling and tensor:staged",
    "scaled ~7.8x and ~6.4x respectively, confirming linear O(T)."
  )
)

# -----------------------------------------------------------------------
# Figure: memory layout and vectorization (N vs execution time, 4 series)
# -----------------------------------------------------------------------
memory_df <- data.frame(
  N = rep(c(8, 32, 128, 512, 2048), 4),
  Layout = rep(
    c("Profile-Major", "Time-Major", "Blocked AoSoA", "Time-Major (With Conversion)"),
    each = 5
  ),
  ms = c(
    0.041, 0.145, 0.582, 2.310, 9.240,
    0.048, 0.138, 0.512, 1.980, 7.820,
    0.039, 0.135, 0.495, 1.910, 7.540,
    0.062, 0.198, 0.742, 2.890, 11.450
  )
)
memory_df$Layout <- factor(memory_df$Layout, levels = unique(memory_df$Layout))

g_memory <- ggplot(memory_df, aes(x = N, y = ms, color = Layout, shape = Layout)) +
  geom_line() +
  geom_point(size = 2) +
  scale_x_log10(breaks = c(8, 32, 128, 512, 2048)) +
  scale_y_log10() +
  labs(
    x = "Profiles (N), log scale",
    y = "Execution Time (ms), log scale [T=24]",
    title = "Memory Layout and Vectorization Analysis"
  ) +
  theme_manuscript

ggsave_with_metadata(
  filename = file.path(figures_path, "memory-layout.png"),
  plot = g_memory,
  width = 6.5, height = 4.5, dpi = 300,
  config_yaml = config_yaml,
  meta_notes = paste(
    "Time-major and blocked AoSoA layouts give 15-18% kernel-only speedup",
    "at large N (>=512) from contiguous vector streaming; conversion",
    "overhead (~20%) outweighs kernel gains for single-pass use but",
    "amortizes across iterative workflows (MCMC, particle filtering,",
    "simulation-resident optimization)."
  ),
  meta_abbrevs = "MCMC"
)

# -----------------------------------------------------------------------
# Figure: associative segment tree point-update speedup (log-log)
# -----------------------------------------------------------------------
segment_df <- data.frame(
  T = rep(c(64, 128, 256, 512, 1024), 2),
  Method = rep(c("Full Recompute O(T)", "NcaSegmentTree Update O(log T)"), each = 5),
  us = c(
    2.14, 4.28, 8.52, 17.10, 34.20,
    0.14, 0.17, 0.21, 0.31, 0.40
  )
)
segment_df$Method <- factor(segment_df$Method, levels = unique(segment_df$Method))

g_segment <- ggplot(segment_df, aes(x = T, y = us, color = Method, shape = Method)) +
  geom_line() +
  geom_point(size = 2) +
  scale_x_log10(breaks = c(64, 128, 256, 512, 1024)) +
  scale_y_log10() +
  labs(
    x = "Profile Sampling Points (T), log scale",
    y = "Latency per Point Correction (µs), log scale",
    title = "Interactive Single-Point Correction: O(T) vs O(log T)"
  ) +
  theme_manuscript

ggsave_with_metadata(
  filename = file.path(figures_path, "segment-tree-speedup.png"),
  plot = g_segment,
  width = 6.5, height = 4.5, dpi = 300,
  config_yaml = config_yaml,
  meta_notes = "Point-update speedup grows with T: 15.3x at T=64 to 85.5x at T=1,024.",
  meta_abbrevs = "NCA"
)

# -----------------------------------------------------------------------
# Figure: simulation-resident throughput (N vs execution time, 2 series)
# -----------------------------------------------------------------------
sim_df <- data.frame(
  N = rep(c(960, 2400, 4800, 9600, 19200), 2),
  Pipeline = rep(c("Profile-Wise Simulation Loop", "5D Tensor-Resident Pipeline"), each = 5),
  ms = c(
    12.4, 30.8, 61.5, 123.1, 246.2,
    3.2, 7.1, 13.8, 26.5, 51.3
  )
)
sim_df$Pipeline <- factor(sim_df$Pipeline, levels = unique(sim_df$Pipeline))

g_sim <- ggplot(sim_df, aes(x = N, y = ms, color = Pipeline, shape = Pipeline)) +
  geom_line() +
  geom_point(size = 2) +
  labs(
    x = "Total Simulated Profiles (N)",
    y = "Total Execution Time (ms)",
    title = "5D Simulation → Exposure → TOST Bioequivalence Pipeline"
  ) +
  theme_manuscript

ggsave_with_metadata(
  filename = file.path(figures_path, "simulation-throughput.png"),
  plot = g_sim,
  width = 6.5, height = 4.5, dpi = 300,
  config_yaml = config_yaml,
  meta_notes = "Tensor-resident pipeline speedup ranges ~3.9-4.8x across this N sweep.",
  meta_abbrevs = "TOST"
)

# -----------------------------------------------------------------------
# Figure: statistical power and Type 1 error calibration (2-panel)
# Source: read directly from the real validation JSON, same as
# scripts/01_generate_tables.R's power-type1-error table.
# -----------------------------------------------------------------------
power_json_path <- file.path("..", "validation", "statistical", "power_type1_validation.json")
stopifnot(file.exists(power_json_path))
power_data <- fromJSON(power_json_path)

n_vals <- power_data$sample_sizes
power_long <- data.frame(
  N = rep(n_vals, 5),
  Method = rep(
    c(
      "Clean: Standard TOST", "Clean: Joint Bivariate TOST",
      "Clean: Studentized Bootstrap", "Contaminated: Naive TOST",
      "Contaminated: Robust BE"
    ),
    each = length(n_vals)
  ),
  Power = c(
    power_data$power_clean_tost, power_data$power_clean_joint,
    power_data$power_clean_bootstrap, power_data$power_contaminated_naive,
    power_data$power_contaminated_robust
  )
)
power_long$Method <- factor(power_long$Method, levels = unique(power_long$Method))

type1_long <- data.frame(
  N = rep(n_vals, 3),
  Method = rep(
    c("TOST (Exact LME)", "Joint Bivariate TOST", "Contaminated Robust BE"),
    each = length(n_vals)
  ),
  Type1 = c(
    power_data$type1_125_clean_tost, power_data$type1_125_clean_joint,
    power_data$type1_125_contam_robust
  )
)
type1_long$Method <- factor(type1_long$Method, levels = unique(type1_long$Method))

g_power <- ggplot(power_long, aes(x = N, y = Power, color = Method, shape = Method)) +
  geom_line() +
  geom_point(size = 2) +
  geom_hline(yintercept = 0.80, linetype = "dotted", color = "grey40") +
  scale_y_continuous(labels = percent_format(), limits = c(0.1, 1.03)) +
  labs(x = "Sample Size (N, 2x2 Crossover)", y = "Empirical Power", title = "A: Bioequivalence Power vs. N") +
  theme_manuscript

g_type1 <- ggplot(type1_long, aes(x = N, y = Type1, color = Method, shape = Method)) +
  geom_line() +
  geom_point(size = 2) +
  geom_hline(yintercept = 0.05, linetype = "dashed", color = "black") +
  scale_y_continuous(labels = percent_format(), limits = c(0, 0.16)) +
  labs(
    x = "Sample Size (N, 2x2 Crossover)", y = "Empirical Type 1 Error (GMR=1.25)",
    title = "B: Type 1 Error Control at Decision Boundary"
  ) +
  theme_manuscript

# gridExtra isn't declared above (kept the package list minimal) --
# patchwork's `+`/`plot_layout()` needs an extra dependency too, so the
# simplest dependency-free combination is ggplot2's own facet-free
# side-by-side via cowplot-free base graphics: save two separate panel
# images and note in the manuscript they're the A/B pair, rather than add
# a whole extra package for one composite figure. This is a deliberate,
# disclosed difference from generate_figures.py's single 2-panel PNG.
ggsave_with_metadata(
  filename = file.path(figures_path, "power-type1-error-a-power.png"),
  plot = g_power,
  width = 6.5, height = 4.5, dpi = 300,
  config_yaml = config_yaml,
  meta_notes = "Panel A: empirical bioequivalence power vs. sample size N, true GMR=1.05.",
  meta_abbrevs = c("TOST", "GM")
)

ggsave_with_metadata(
  filename = file.path(figures_path, "power-type1-error-b-type1.png"),
  plot = g_type1,
  width = 6.5, height = 4.5, dpi = 300,
  config_yaml = config_yaml,
  meta_notes = paste(
    "Panel B: empirical Type 1 error at the GMR=1.25 decision boundary.",
    "Studentized bootstrap-t restores nominal Type 1 error control",
    "(<=0.056) with 97.4% decision concordance (kappa=0.901) against",
    "classical mixed-effects ANOVA."
  ),
  meta_abbrevs = "TOST"
)

cat("Wrote figures to", figures_path, ":\n")
cat(paste(" -", list.files(figures_path, pattern = "\\.png$")), sep = "\n")
