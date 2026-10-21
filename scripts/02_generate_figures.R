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
library(patchwork)
library(ragg)

stopifnot(basename(getwd()) == "publication")

config_yaml <- file.path("report", "config.yaml")
figures_path <- file.path("OUTPUTS", "figures")

# ---- Design parameters shared by every figure ------------------------------
# Typeface and theme: ggplot2 defaults (default sans, theme_bw) with the legend
# at the bottom, so the figures read as ordinary analysis output.
fig_family <- ""

# Colour: three Okabe-Ito hues (blue, vermillion, bluish green) plus
# reddish purple, validated for colour-vision deficiency and contrast against
# a white surface (dataviz validate_palette.js: the three-hue core passes every
# check; reddish purple passes with a contrast warning, so lines also differ
# in a legend entry rather than by colour alone). Neutral inks carry
# reference marks.
pal <- c(blue = "#0072B2", vermillion = "#D55E00", green = "#009E73",
         purple = "#CC79A7", ink = "#222222", mid = "#6B6B6B", faint = "#BDBDBD")

theme_ms <- function(base_size = 9) {
  theme_bw(base_size = base_size) +
    theme(legend.position = "bottom", legend.title = element_blank(),
          plot.tag = element_text(face = "bold"))
}

# Common y limits (log scale) for panels that share a y axis.
shared_ylim <- function(...) {
  y <- unlist(lapply(list(...), function(d) c(d$ratio, d$lo, d$hi)))
  r <- range(log10(y))
  10^(r + c(-1, 1) * 0.04 * diff(r))
}

# Save at page width with a font-aware device.
save_fig <- function(file, plot, height, notes, abbrevs = NULL) {
  ggsave_with_metadata(
    filename = file.path(figures_path, file), plot = plot,
    width = 6.5, height = height, dpi = 300, device = ragg::agg_png,
    config_yaml = config_yaml, meta_notes = notes, meta_abbrevs = abbrevs
  )
}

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
            family = fig_family, size = 3.4) +
  geom_text(data = long_rows, aes(x = x_occasion, y = y, label = occasion),
            family = fig_family, size = 3.4) +
  geom_text(data = long_rows, aes(x = x_actual, y = y, label = actual_time),
            family = fig_family, size = 3.4) +
  geom_text(data = long_rows, aes(x = x_concentration, y = y, label = concentration),
            family = fig_family, size = 3.4) +
  annotate("text", x = 2.45, y = 9.15, label = "Long-format observations",
           fontface = "bold", size = 4.1, family = fig_family) +
  annotate("segment", x = 4.95, xend = 5.85, y = 6.0, yend = 6.0,
           linewidth = 0.7, color = "#355C7D",
           arrow = grid::arrow(length = grid::unit(0.14, "inches"), type = "closed")) +
  annotate("text", x = 5.4, y = 6.45, label = "reshape by profile\nand occasion",
           size = 3.2, color = "#355C7D", family = fig_family) +
  geom_tile(data = tensor_cells, aes(x = x, y = y, fill = fill),
            width = 0.78, height = 0.62, color = "grey60", linewidth = 0.35) +
  geom_text(data = tensor_cells, aes(x = x, y = y, label = value),
            size = 3.5, family = fig_family) +
  geom_text(data = tensor_headers, aes(x = x, y = y, label = occasion),
            fontface = "bold", size = 3.3, family = fig_family) +
  geom_text(data = tensor_row_labels, aes(x = x, y = y, label = profile),
            fontface = "bold", size = 3.3, family = fig_family) +
  annotate("text", x = 8.82, y = 9.15, label = "Paired tensors with the same index",
           fontface = "bold", size = 4.1, family = fig_family) +
  annotate("text", x = 8.82, y = 8.58, label = "Concentration tensor C",
           fontface = "bold", size = 3.8, color = "#2E6171", family = fig_family) +
  annotate("text", x = 8.82, y = 5.08, label = "Actual-time tensor A",
           fontface = "bold", size = 3.8, color = "#8A6A25", family = fig_family) +
  annotate("text", x = 8.82, y = 1.92,
           label = "Rows retain profiles; columns align\nnominal occasions. Each cell in C keeps\nits matching actual time in A.",
           size = 3.4, family = fig_family) +
  scale_fill_manual(values = c("concentration" = "#DDEEF3", "actual time" = "#F3EACF")) +
  coord_cartesian(xlim = c(0, 11.2), ylim = c(1.3, 9.55), expand = FALSE, clip = "off") +
  theme_void(base_family = fig_family) +
  theme(legend.position = "none", plot.margin = margin(8, 12, 8, 8))

ggsave_with_metadata(
  filename = file.path(figures_path, "data-construct.png"),
  plot = g_data_construct,
  width = 7.2, height = 5.2, dpi = 300, device = ragg::agg_png,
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
# Measured data for all of the figures below: OUTPUTS/validation/ (see
# scripts/results_data.R and OUTPUTS/validation/README.md).
# -----------------------------------------------------------------------
source("scripts/results_data.R")

# Width of the Criterion intervals relative to the mean time, and the
# departure between two complete runs, for the figure notes (computed from
# the measured data, not typed in).
ci_note <- function(harnesses) {
  b <- bench[bench$harness %in% harnesses, ]
  w <- (b$high_us - b$low_us) / b$mean_us
  rep <- read.csv(file.path("OUTPUTS", "validation", "benchmark-measurements-replicate.csv"),
                  stringsAsFactors = FALSE)
  key <- function(x) paste(x$harness, x$group, x$condition, x$size)
  d <- median(abs(rep$mean_us[match(key(bench), key(rep))] / bench$mean_us - 1), na.rm = TRUE)
  sprintf(paste(
    "Bars are the 95%% confidence intervals of the mean time from Criterion; they reflect",
    "the noise of repeating one computation on one batch, not variation between",
    "batches, runs, or machines, and are narrow (median width %.1f%% of the mean,",
    "at most %.0f%%), so most are hidden by the points. Two complete runs differed",
    "by a median of %.1f%% (Supplemental 2)."),
    100 * median(w), 100 * max(w), 100 * d)
}

# Time of a series relative to a baseline measured at the same size. The
# interval is the conservative ratio of the two Criterion confidence
# intervals (lower bound over the baseline's upper bound, and vice versa).
rel_series <- function(h, g, cond, base, sizes, label) {
  do.call(rbind, lapply(sizes, function(s) {
    x <- bmx(h, g, cond, s); b <- bmx(h, g, base, s)
    data.frame(size = s, series = label, ratio = x[["mean"]] / b[["mean"]],
               lo = x[["low"]] / b[["high"]], hi = x[["high"]] / b[["low"]])
  }))
}

# One panel of a sweep on log axes: points and lines per series, intervals as
# thin bars, an optional reference line, and a legend shared with its row.
sweep_panel <- function(d, values, linetypes, xbreaks, ybreaks, xlab, ylab, title,
                        ylim, ref = NULL, tag = NULL) {
  d$series <- factor(d$series, levels = names(values))
  ggplot(d, aes(size, ratio, colour = series, linetype = series, group = series)) +
    (if (!is.null(ref)) geom_hline(yintercept = ref, colour = pal[["ink"]], linewidth = 0.5)) +
    geom_linerange(aes(ymin = lo, ymax = hi), linetype = "solid", linewidth = 0.35,
                   show.legend = FALSE) +
    geom_line(linewidth = 0.6) +
    geom_point(size = 1.5) +
    scale_colour_manual(values = values) +
    scale_linetype_manual(values = linetypes) +
    scale_x_log10(breaks = xbreaks) +
    scale_y_log10(breaks = ybreaks, limits = ylim, labels = label_number(drop0trailing = TRUE)) +
    labs(x = xlab, y = ylab, title = title, tag = tag) +
    theme_ms() +
    theme(plot.title = element_text(size = rel(1)))
}

# A row of two panels sharing one legend.
row2 <- function(left, right) (left | right) + plot_layout(guides = "collect") &
  theme(legend.position = "bottom")

# -----------------------------------------------------------------------
# Figure: exposure kernel -- implementations and memory layouts
# Two sweeps (profile count at 24 samples, samples per profile at 128
# profiles) for two comparisons: the implementations relative to the
# profile-wise reference, and the layouts relative to the profile-major kernel.
# -----------------------------------------------------------------------
grid <- function(h, g) sort(unique(as.numeric(bench$size[bench$harness == h & bench$group == g])))   # sizes measured, from the data
n_vals <- grid("auc", "exposure_metrics")
t_vals <- grid("auc", "exposure_metrics_by_time")

impl <- function(sizes, grp) rbind(
  rel_series("auc", grp, "tensor:fused", "reference", sizes, "Fused kernel"),
  rel_series("auc", grp, "tensor:eager", "reference", sizes, "Eager tensor")
)
lay <- function(sizes, grp) {
  b <- "profile_major:exposure_only"          # the same work (the exposure kernel alone) in every layout
  rbind(
    rel_series("layout_simd", grp, "blocked_aosoa:exposure_only", b, sizes, "Blocked"),
    rel_series("layout_simd", grp, "blocked_aosoa:exposure_with_conversion", b, sizes, "Blocked, with conversion"),
    rel_series("layout_simd", grp, "time_major:exposure_only", b, sizes, "Time-major"),
    rel_series("layout_simd", grp, "time_major:exposure_with_conversion", b, sizes, "Time-major, with conversion")
  )
}
impl_cols <- c("Fused kernel" = pal[["blue"]], "Eager tensor" = pal[["vermillion"]])
impl_lt <- c("Fused kernel" = "solid", "Eager tensor" = "solid")
lay_cols <- c("Blocked" = pal[["blue"]], "Blocked, with conversion" = pal[["blue"]],
              "Time-major" = pal[["vermillion"]], "Time-major, with conversion" = pal[["vermillion"]])
lay_lt <- c("Blocked" = "solid", "Blocked, with conversion" = "dashed",
            "Time-major" = "solid", "Time-major, with conversion" = "dashed")

da <- impl(n_vals, "exposure_metrics"); db <- impl(t_vals, "exposure_metrics_by_time")
dc <- lay(n_vals, "layout_by_profiles_t24"); dd <- lay(t_vals, "layout_by_time_n128")
yl_top <- shared_ylim(da, db); yl_bot <- shared_ylim(dc, dd)
yb_top <- c(1, 1.5, 2, 3); yb_bot <- c(1, 1.1, 1.25, 1.5)
pa <- sweep_panel(da, impl_cols, impl_lt, n_vals, yb_top, "Profiles (N)", "Time relative to reference",
                  "24 samples per profile", yl_top, ref = 1, tag = "a")
pb <- sweep_panel(db, impl_cols, impl_lt, t_vals, yb_top, "Samples per profile (T)", NULL,
                  "128 profiles", yl_top, ref = 1, tag = "b")
pc <- sweep_panel(dc, lay_cols, lay_lt, n_vals, yb_bot, "Profiles (N)", "Time relative to profile-major",
                  "24 samples per profile", yl_bot, ref = 1, tag = "c")
pd <- sweep_panel(dd, lay_cols, lay_lt, t_vals, yb_bot, "Samples per profile (T)", NULL,
                  "128 profiles", yl_bot, ref = 1, tag = "d")

g_exposure <- row2(pa, pb) / row2(pc, pd)

save_fig(
  "exposure-kernel.png", g_exposure, height = 6.6,
  notes = paste(
    "Top: eager tensor and fused exposure implementations relative to the",
    "profile-wise reference. Bottom: blocked [N/8,T,8] and time-major [T,N]",
    "layouts relative to the profile-major [N,T] kernel, dashed when the",
    "conversion from profile-major is included. Log axes. Each bar is the",
    "conservative ratio of the intervals of the two times, the lower bound over",
    "the upper bound of the other and the reverse.",
    ci_note(c("auc", "layout_simd")),
    "Single thread, f64."
  )
)

# -----------------------------------------------------------------------
# Figure: terminal suffix selection -- cost per sample, and its decomposition
# Sweeps: 64 profiles with 12 to 1,536 samples, and 24 samples with 8 to
# 8,192 profiles; four conditions (harness terminal_sweep).
# -----------------------------------------------------------------------
tt_vals <- grid("terminal_sweep", "terminal_by_time")
tn_vals <- grid("terminal_sweep", "terminal_by_profiles_t24")
cond_lab <- c("reference:refit" = "Reference, refit", "reference:rolling" = "Reference, rolling",
              "tensor:eager" = "Tensor, eager", "tensor:staged" = "Tensor, staged")
cost_cols <- c("Reference, refit" = pal[["vermillion"]], "Reference, rolling" = pal[["vermillion"]],
               "Tensor, eager" = pal[["blue"]], "Tensor, staged" = pal[["blue"]])
cost_lt <- c("Reference, refit" = "dashed", "Reference, rolling" = "solid",
             "Tensor, eager" = "dashed", "Tensor, staged" = "solid")
cost_series <- function(grp, sizes, n_profiles, n_samples) {
  do.call(rbind, lapply(names(cond_lab), function(k) do.call(rbind, lapply(sizes, function(s) {
    x <- bmx("terminal_sweep", grp, k, s)
    per <- 1000 / ((if (is.null(n_profiles)) s else n_profiles) * (if (is.null(n_samples)) s else n_samples))
    data.frame(size = s, series = cond_lab[[k]], ratio = x[["mean"]] * per,
               lo = x[["low"]] * per, hi = x[["high"]] * per)
  }))))
}
ratio3 <- function(grp, sizes) rbind(
  rel_series("terminal_sweep", grp, "reference:refit", "reference:rolling", sizes, "S_math (refit / rolling)"),
  rel_series("terminal_sweep", grp, "reference:rolling", "tensor:staged", sizes, "S_execution (rolling / staged)"),
  rel_series("terminal_sweep", grp, "reference:refit", "tensor:staged", sizes, "S_combined (refit / staged)")
)
rat_cols <- c("S_math (refit / rolling)" = pal[["vermillion"]], "S_execution (rolling / staged)" = pal[["blue"]],
              "S_combined (refit / staged)" = pal[["ink"]])
rat_lt <- c("S_math (refit / rolling)" = "solid", "S_execution (rolling / staged)" = "solid",
            "S_combined (refit / staged)" = "solid")

d_ta <- cost_series("terminal_by_time", tt_vals, 64, NULL)
d_tb <- cost_series("terminal_by_profiles_t24", tn_vals, NULL, 24)
d_tc <- ratio3("terminal_by_time", tt_vals)
d_td <- ratio3("terminal_by_profiles_t24", tn_vals)
yl_t1 <- shared_ylim(d_ta, d_tb); yl_t2 <- shared_ylim(d_tc, d_td)
yb_t1 <- c(40, 80, 160, 320, 640); yb_t2 <- c(1, 2, 5, 10, 20)
ta <- sweep_panel(d_ta, cost_cols, cost_lt, tt_vals, yb_t1, "Samples per profile (T)", "Time per profile-sample (ns)",
                  "64 profiles", yl_t1, tag = "a")
tb <- sweep_panel(d_tb, cost_cols, cost_lt, tn_vals, yb_t1, "Profiles (N)", NULL,
                  "24 samples per profile", yl_t1, tag = "b")
tc <- sweep_panel(d_tc, rat_cols, rat_lt, tt_vals, yb_t2, "Samples per profile (T)", "Time ratio",
                  "64 profiles", yl_t2, ref = 1, tag = "c")
td <- sweep_panel(d_td, rat_cols, rat_lt, tn_vals, yb_t2, "Profiles (N)", NULL,
                  "24 samples per profile", yl_t2, ref = 1, tag = "d")

g_terminal <- row2(ta, tb) / row2(tc, td)

save_fig(
  "terminal-selection.png", g_terminal, height = 6.6,
  notes = paste(
    "Top: time per profile-sample for terminal suffix selection under four",
    "conditions (dashed: refit every suffix and eager candidate frontier;",
    "solid: rolling statistics and staged selection). Bottom: the ratios",
    "S_math = refit/rolling, S_execution = rolling/staged and",
    "S_combined = refit/staged. Log axes.",
    ci_note("terminal_sweep"),
    "Single thread, f64."
  )
)

# -----------------------------------------------------------------------
# Figure: agreement with PKNCA, one panel per quantity
# The comparator (y) against opnca (x) for every value compared: 300 simulated profiles
# (scripts/pknca_simulated.R), the pinned fixtures (tensor engine), the
# five-participant example under matched policies (scripts/pknca_crosscheck.R),
# and the censored terminal fit.
# -----------------------------------------------------------------------
sim <- read.csv(file.path("OUTPUTS", "tables", "pknca-simulated-data.csv"))
fx <- read.csv(file.path("OUTPUTS", "validation", "pknca-fixture-agreement.csv"))
tb <- read.csv(file.path("OUTPUTS", "validation", "tobit-agreement.csv"))
m5 <- read.csv(file.path("OUTPUTS", "tables", "pknca-crosscheck-data.csv"))
th <- read.csv(file.path("OUTPUTS", "tables", "reference-datasets-data.csv"))

qty <- c(cmax = "Cmax", tmax = "Tmax", clast = "Clast", tlast = "Tlast",
         auclast = "AUClast", aumclast = "AUMClast", aucinf = "AUCinf",
         aumcinf = "AUMCinf", lambda_z = "\u03bbz", half_life = "t1/2",
         cl = "CL or CL/F", vz = "Vz or Vz/F")
canon <- function(x) {
  x <- gsub("\\.", "_", x)
  x <- sub("^clast_obs$", "clast", x)
  x <- sub("^(aucinf|aumcinf)_obs$", "\\1", x)
  x <- sub("^aumcinf_pred$", "aumcinf", x)
  x <- sub("^cl_obs$", "cl", x)
  x <- sub("^cl_f$", "cl", x)
  x <- sub("^vz_f$", "vz", x)
  sub("^vz_obs$", "vz", x)
}
src_levels <- c("Simulated profiles", "Fixtures", "Five participants", "Censored terminal fit",
                "Theoph, PKNCA", "Theoph, NonCompart", "Indometh, PKNCA", "Indometh, NonCompart")
mk_cmp <- function(metric, pknca, opnca, src)
  data.frame(q = canon(metric), pknca = pknca, opnca = opnca, src = src)
tb$comparator[tb$metric == "slope"] <- -tb$comparator[tb$metric == "slope"]
tb$opnca[tb$metric == "slope"] <- -tb$opnca[tb$metric == "slope"]
tb$metric[tb$metric == "slope"] <- "lambda_z"
cmp <- rbind(
  mk_cmp(sim$metric, sim$pknca, sim$opnca, src_levels[1]),
  mk_cmp(fx$metric, fx$comparator, fx$tensor, src_levels[2]),
  mk_cmp(m5$metric, m5$pknca, m5$opnca, src_levels[3]),
  mk_cmp(tb$metric, tb$comparator, tb$opnca, src_levels[4]),
  mk_cmp(th$metric[th$dataset == "Theoph"], th$pknca[th$dataset == "Theoph"], th$opnca[th$dataset == "Theoph"], src_levels[5]),
  mk_cmp(th$metric[th$dataset == "Theoph"], th$noncompart[th$dataset == "Theoph"], th$opnca[th$dataset == "Theoph"], src_levels[6]),
  mk_cmp(th$metric[th$dataset == "Indometh"], th$pknca[th$dataset == "Indometh"], th$opnca[th$dataset == "Indometh"], src_levels[7]),
  mk_cmp(th$metric[th$dataset == "Indometh"], th$noncompart[th$dataset == "Indometh"], th$opnca[th$dataset == "Indometh"], src_levels[8])
)
cmp <- cmp[cmp$q %in% names(qty) & !is.na(cmp$pknca) & !is.na(cmp$opnca), ]
cmp$src <- factor(cmp$src, levels = src_levels)
stopifnot(all(cmp$pknca > 0), all(cmp$opnca > 0))
cmp$rel <- abs(cmp$opnca - cmp$pknca) / cmp$pknca
fx_ref <- data.frame(q = canon(fx$metric), rel = abs(fx$reference - fx$comparator) / fx$comparator)
max_rel <- tapply(c(cmp$rel, fx_ref$rel[fx_ref$q %in% names(qty)]),
                  c(cmp$q, fx_ref$q[fx_ref$q %in% names(qty)]), max)

cmp_cols <- setNames(c(pal[["blue"]], pal[["vermillion"]], pal[["purple"]], pal[["green"]],
                       pal[["ink"]], pal[["mid"]], pal[["ink"]], pal[["mid"]]), src_levels)
cmp_shapes <- setNames(c(16, 17, 15, 18, 1, 4, 2, 3), src_levels)
cmp_sizes <- setNames(c(1.2, 2, 2, 2.6, 2.4, 2.4, 2.4, 2.4), src_levels)

tick_lab <- function(x) vapply(x, function(v) format(v, scientific = v < 0.001, trim = TRUE), "")
cmp_panel <- function(q) {
  d <- cmp[cmp$q == q, ]
  lim <- range(c(d$pknca, d$opnca))
  pad <- max(0.05 * diff(log(lim)), 0.12)
  lim <- exp(mean(log(lim)) + c(-1, 1) * (diff(log(lim)) / 2 + pad))
  br <- unique(signif(exp(seq(log(lim[1]), log(lim[2]), length.out = 5)[2:4]), 1))
  br <- br[c(TRUE, diff(log(br)) > 0.25 * diff(log(lim)))] # no crowded ticks
  # Series absent from the panel get empty rows so every panel has one legend.
  absent <- setdiff(src_levels, as.character(d$src))
  d <- d[order(d$src), c("pknca", "opnca", "src")]
  if (length(absent)) d <- rbind(d, data.frame(pknca = NA_real_, opnca = NA_real_,
                                               src = factor(absent, levels = src_levels)))
  ggplot(d, aes(opnca, pknca, colour = src, shape = src, size = src)) +
    geom_abline(slope = 1, intercept = 0, colour = pal[["ink"]], linewidth = 0.4) +
    geom_point(alpha = 0.7, na.rm = TRUE) +
    scale_colour_manual(values = cmp_cols, limits = src_levels) +
    scale_shape_manual(values = cmp_shapes, limits = src_levels) +
    scale_size_manual(values = cmp_sizes, limits = src_levels) +
    scale_x_log10(limits = lim, breaks = br, labels = tick_lab, guide = guide_axis(check.overlap = TRUE)) +
    scale_y_log10(limits = lim, breaks = br, labels = tick_lab) +
    labs(x = NULL, y = NULL, title = qty[[q]],
         subtitle = sprintf("n = %d, max. diff. %s", sum(!is.na(d$pknca)),
                            if (max_rel[[q]] == 0) "0" else formatC(max_rel[[q]], format = "e", digits = 1))) +
    theme_ms() +
    theme(plot.title = element_text(size = rel(1)),
          plot.subtitle = element_text(size = rel(0.8)))
}
g_cmp <- wrap_plots(lapply(names(qty), cmp_panel), ncol = 4, guides = "collect") &
  theme(legend.position = "bottom") &
  guides(colour = guide_legend(nrow = 2, override.aes = list(size = 2.2, alpha = 1)),
         shape = guide_legend(nrow = 2), size = "none")
g_cmp <- g_cmp + plot_annotation(
  caption = "Comparator (vertical axes) against opnca (horizontal axes); the line is identity; max. diff. is relative",
  theme = theme(plot.caption = element_text(hjust = 0.5)))

save_fig(
  "pknca-agreement.png", g_cmp, height = 6,
  notes = paste(
    "The comparator, PKNCA or NonCompart (vertical axis), against opnca (horizontal axis) for every value",
    "compared, on log axes with the line of identity. One panel per quantity:",
    sprintf("%d simulated profiles, the pinned fixtures (tensor engine), the five", length(unique(sim$profile))),
    "participants of the example under matched policies, the censored",
    "terminal fit (lambda_z and t1/2), and the Theoph (oral) and Indometh",
    "(intravenous bolus, with the concentration at the dose time back-extrapolated)",
    "data sets against PKNCA and against NonCompart. The largest relative difference includes the",
    "reference engine for the fixtures. CL/F and Vz/F (volume of distribution",
    "in the terminal slope) are for the extravascular profiles, CL and Vz for the intravenous ones."
  ),
  abbrevs = c("AUC", "AUMC", "CL", "BLQ", "PKNCA")
)

# -----------------------------------------------------------------------
# Figure: samples removed (scripts/sampling_schedules.R). The first and last sample of
# each participant are kept, and all subsets of at least 2 of the interior samples are
# analyzed. Top row Theoph, bottom row simulated profiles; left: difference of AUClast
# and Cmax from the full profile; right: share of profiles with an estimable lambda_z.
# -----------------------------------------------------------------------
ss_all <- read.csv(file.path("OUTPUTS", "tables", "sampling-schedules-data.csv"), stringsAsFactors = FALSE)
ss_n_interior <- max(ss_all$n_samples) - 2
ser_levels <- c("AUClast, median", "AUClast, 95th percentile", "Cmax, median", "Cmax, 95th percentile")
s_cols <- c("AUClast, median" = pal[["blue"]], "AUClast, 95th percentile" = pal[["blue"]],
            "Cmax, median" = pal[["vermillion"]], "Cmax, 95th percentile" = pal[["vermillion"]])
s_lt <- c("AUClast, median" = "solid", "AUClast, 95th percentile" = "dashed",
          "Cmax, median" = "solid", "Cmax, 95th percentile" = "dashed")
err_long <- function(x) do.call(rbind, lapply(c("auclast", "cmax"), function(m) {
  y <- x[x$metric == m, ]
  do.call(rbind, lapply(split(y, y$k_lost), function(z) {
    nm <- c(auclast = "AUClast", cmax = "Cmax")[[m]]
    data.frame(k = z$k_lost[1], series = paste(nm, c("median", "95th percentile"), sep = ", "),
               pct = 100 * c(median(abs(z$rel_err)), quantile(abs(z$rel_err), 0.95, names = FALSE)))
  }))
}))
panel_err <- function(x, title, tag) {
  e <- err_long(x); e$series <- factor(e$series, levels = ser_levels)
  ggplot(e, aes(k, pct, colour = series, linetype = series)) +
    geom_hline(yintercept = 10, colour = pal[["ink"]], linewidth = 0.4) +
    geom_line(linewidth = 0.7) + geom_point(size = 1.4) +
    scale_colour_manual(values = s_cols) + scale_linetype_manual(values = s_lt) +
    scale_x_continuous(breaks = 0:max(x$k_lost)) + coord_cartesian(ylim = c(0, 65)) +
    labs(title = title, x = "Interior samples lost", y = "Absolute difference (%)", tag = tag) +
    guides(colour = guide_legend(nrow = 2)) + theme_ms()
}
panel_lz <- function(x, title, tag, unit = "participant") {
  l <- x[x$metric == "lambda_z", ]
  all_ <- aggregate(I(status == "ok") ~ k_lost, l, mean); names(all_)[2] <- "share"; all_$series <- paste0("All ", unit, "s")
  sub_ <- aggregate(I(status == "ok") ~ k_lost + subject, l, mean); names(sub_)[3] <- "share"; sub_$series <- paste0("Single ", unit)
  ggplot() +
    geom_line(data = sub_, aes(k_lost, 100 * share, group = subject, colour = series), linewidth = 0.3, alpha = 0.6) +
    geom_line(data = all_, aes(k_lost, 100 * share, colour = series), linewidth = 0.9) +
    geom_point(data = all_, aes(k_lost, 100 * share, colour = series), size = 1.4) +
    scale_colour_manual(values = setNames(c(pal[["green"]], pal[["faint"]]), c(paste0("All ", unit, "s"), paste0("Single ", unit)))) +
    scale_x_continuous(breaks = 0:max(x$k_lost)) +
    labs(title = title, x = "Interior samples lost", y = "Profiles with lambda_z (%)", tag = tag) + theme_ms()
}
th_d <- ss_all[ss_all$dataset == "Theoph", ]; sm_d <- ss_all[ss_all$dataset == "Simulated", ]
t_th <- sprintf("Theoph (%d participants)", length(unique(th_d$subject)))
t_sm <- sprintf("Simulated (%d profiles)", length(unique(sm_d$subject)))
g_sampling <- (panel_err(th_d, t_th, "a") + panel_lz(th_d, t_th, "b")) /
              (panel_err(sm_d, t_sm, "c") + panel_lz(sm_d, t_sm, "d", unit = "profile"))

save_fig(
  "sampling-schedules.png", g_sampling, height = 6.4,
  notes = paste(
    "Samples removed from the Theoph participants (a, b) and from simulated profiles with the same sampling structure (c, d).",
    sprintf("The first and last sample of each participant or simulated profile were kept, and every subset of at least 2 of the %d interior samples was analyzed", ss_n_interior),
    sprintf("(%s and %s profiles of %d to %d samples); each result is compared with the result for the full profile of the same participant or simulated profile.",
            format(length(unique(paste(th_d$subject, th_d$schedule))), big.mark = ","),
            format(length(unique(paste(sm_d$subject, sm_d$schedule))), big.mark = ","), min(ss_all$n_samples), max(ss_all$n_samples)),
    "(a, c) Median and 95th percentile of the absolute relative difference of AUClast and Cmax by the number of interior samples lost; the line marks 10%.",
    "(b, d) Share of the profiles in which lambda_z could be estimated."
  ),
  abbrevs = c("AUC")
)

cat("Wrote figures to", figures_path, ":\n")
cat(paste(" -", list.files(figures_path, pattern = "\\.png$")), sep = "\n")
