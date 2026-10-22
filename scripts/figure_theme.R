# Design parameters shared by the ggplot2 figures (scripts/02_generate_figures.R, scripts/02b_exploration_figures.R).
# Sourced from publication/.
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

