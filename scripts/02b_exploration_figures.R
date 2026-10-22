#| packages:
#|   - ggplot2
#|   - jsonlite
#|   - scales
# Figures of the exploration (evidence cycle; comparisons of the tensor form with matched profile-wise
# implementations) as reportifyr artifacts (OUTPUTS/figures/*.png + sidecar .json), consumed through
# `{rpfy}:<filename>` magic strings in sections/03_results.qmd and sections/02_materials_and_methods.qmd.
# Standalone so that the figures of scripts/02_generate_figures.R are not regenerated.
#
# Data: OUTPUTS/tensor_win/ (scripts/tensor_win), OUTPUTS/ml/ (scripts/ml_data_form).
# Run from publication/: Rscript scripts/02b_exploration_figures.R

library(reportifyr)
library(ggplot2)
library(jsonlite)
library(scales)
library(patchwork)
library(ragg)

stopifnot(basename(getwd()) == "publication")
source(file.path("scripts", "figure_theme.R"))
TW <- file.path("OUTPUTS", "tensor_win"); ML <- file.path("OUTPUTS", "ml")

# -----------------------------------------------------------------------
# Figure: the evidence cycle (hypothesis, scientific contract, independent check, matched comparator,
# acceptance decision, revised claim or stopped branch), with the instance of each step in this project.
# -----------------------------------------------------------------------
# Boxes in inches (the figure is 6.5 in wide), three columns by two rows, read as 1-2-3 left to right on the top row,
# then 4-5-6 right to left on the bottom row so that the revised claim (6) sits under the hypothesis (1) it feeds.
steps <- data.frame(
  n = 1:6,
  title = c("Hypothesis", "Scientific contract", "Independent check", "Matched comparator", "Acceptance decision", "Claim revised or\nbranch stopped"),
  example = c("Tensor execution speeds\nup batched NCA",
              "Estimand, actual times, BLQ\nand missing-data policy;\nobserved-only kept apart\nfrom model-assisted",
              "Closed forms, a separately\nwritten engine, PKNCA and\nNonCompart",
              "Same language, flags,\nprecision, threads and policy;\nrefit, rolling and tensor",
              "Threshold recorded in a\nlocal protocol before the run",
              "Gain credited to reuse of\nsums; speed claims\nrelabelled or withdrawn"),
  col = c(1, 2, 3, 3, 2, 1), row = c(1, 1, 1, 2, 2, 2), stringsAsFactors = FALSE)
bw <- 1.85; bh <- 1.45; gap_x <- 0.45
steps$xmin <- (steps$col - 1) * (bw + gap_x); steps$xmax <- steps$xmin + bw
steps$ymax <- ifelse(steps$row == 1, 3.4, 1.5); steps$ymin <- steps$ymax - bh
steps$xc <- (steps$xmin + steps$xmax) / 2
txt_title <- 3.2; txt_ex <- 2.9       # ggplot2 mm: about 9 pt and 8 pt
arr <- arrow(length = unit(0.11, "in"), type = "closed")
seg <- function(x, xend, y, yend) annotate("segment", x = x, xend = xend, y = y, yend = yend, arrow = arr, colour = pal[["ink"]], linewidth = 0.5)
g_cycle <- ggplot(steps) +
  geom_rect(aes(xmin = xmin, xmax = xmax, ymin = ymin, ymax = ymax), fill = "#EAF1F7", colour = pal[["blue"]], linewidth = 0.5) +
  geom_text(aes(xmin + 0.1, ymax - 0.12, label = n), hjust = 0, vjust = 1, size = txt_title, colour = pal[["mid"]]) +
  geom_text(aes(xc, ymax - 0.12, label = title), vjust = 1, size = txt_title, fontface = "bold", lineheight = 0.95) +
  geom_text(aes(xc, ymax - 0.58, label = example), vjust = 1, size = txt_ex, lineheight = 1.0) +
  seg(bw + 0.03, bw + gap_x - 0.03, 2.675, 2.675) +                                        # 1 to 2
  seg(2 * bw + gap_x + 0.03, 2 * bw + 2 * gap_x - 0.03, 2.675, 2.675) +                    # 2 to 3
  seg(2 * (bw + gap_x) + bw / 2, 2 * (bw + gap_x) + bw / 2, 1.95 - 0.03, 1.5 + 0.03) +     # 3 to 4
  seg(2 * (bw + gap_x) - 0.03, 2 * bw + gap_x + 0.03, 0.775, 0.775) +                      # 4 to 5
  seg(bw + gap_x - 0.03, bw + 0.03, 0.775, 0.775) +                                        # 5 to 6
  seg(bw / 2, bw / 2, 1.5 + 0.03, 1.95 - 0.03) +                                           # 6 to 1: the next hypothesis
  annotate("text", x = bw / 2 + 0.15, y = 1.725, label = "The revised claim starts the next hypothesis", hjust = 0, size = 2.8, colour = pal[["mid"]]) +
  coord_fixed(xlim = c(-0.02, 3 * bw + 2 * gap_x + 0.02), ylim = c(0.03, 3.43), expand = FALSE) +
  theme_void() + theme(plot.margin = margin(2, 2, 2, 2))

save_fig(
  "evidence-cycle.png", g_cycle, height = 3.45,
  notes = paste(
    "Cycle by which each claim of the exploration was handled, read along the arrows from 1 to 6; the revised claim or stopped branch is the starting point of the next hypothesis.",
    "Each step left an artifact (specification, test, protocol, raw measurements, or change of wording), and the examples are those of this project.",
    "The criteria were operational choices of this project and are not proposed as general standards."
  ),
  abbrevs = c("NCA", "BLQ")
)

# -----------------------------------------------------------------------
# Figure: comparisons of the tensor form with a matched profile-wise implementation
# (a) kernel with profiles in the lanes, (b) automatic differentiation, (c) graphics processor,
# (d) networks given tensor tokens or records. Panels a to c are speed ratios, d is a ratio of errors.
# -----------------------------------------------------------------------
lab_speed <- "Speed relative to the matched\nprofile-wise comparator"

# (a) E2: lanes over the better profile-wise kernel, by structure, build and number of profiles
e2 <- read.csv(file.path(TW, "e2_fim_kernel_ratios.csv"), stringsAsFactors = FALSE)
e2 <- e2[e2$n %in% c(1024, 4096), ]
a_dat <- data.frame(
  x = ifelse(e2$structure == "one_compartment", "One\ncompartment", "Two\ncompartments"),
  ratio = e2$c8_vs_best,
  Build = ifelse(e2$build == "default", "Default target", "Native target"),
  Profiles = trimws(format(e2$n, big.mark = ",")))
a_thr <- 1.5
p_a <- ggplot(a_dat, aes(x, ratio, colour = Build, shape = Profiles)) +
  geom_hline(yintercept = 1, colour = pal[["faint"]], linewidth = 0.4) +
  geom_hline(yintercept = a_thr, colour = pal[["ink"]], linewidth = 0.4, linetype = "dashed") +
  geom_point(size = 2.2, position = position_dodge(width = 0.45)) +
  annotate("text", x = 2.45, y = a_thr * 1.06, label = "declared 1.5", size = 2.5, hjust = 1, colour = pal[["ink"]]) +
  scale_colour_manual(values = c("Default target" = pal[["blue"]], "Native target" = pal[["vermillion"]])) +
  scale_shape_manual(values = c("1,024" = 16, "4,096" = 17)) +
  scale_y_log10(breaks = c(0.5, 0.7, 1, 1.5, 2), limits = c(0.55, 2.2)) +
  labs(title = "Kernel with profiles in the lanes", x = NULL, y = lab_speed, tag = "a") +
  guides(colour = guide_legend(nrow = 2), shape = guide_legend(nrow = 2)) + theme_ms()

# (b) E3: speed of batched automatic differentiation and of the library's loop relative to a lean scalar loop
vm <- fromJSON(file.path(TW, "e3_gradients_vm.json"))
b_dat <- do.call(rbind, lapply(names(vm$cost_per_iteration), function(s) {
  z <- vm$cost_per_iteration[[s]]
  data.frame(S = as.integer(s), Comparator = c("Batched automatic\ndifferentiation", "Library loop over\nparticipants"),
             ratio = z$rust_lean_scalar_loop_s / c(z$torch_batched_autograd_cpu_1thread_s, z$rust_library_per_subject_loop_s))
}))
b_dat$Participants <- factor(trimws(format(b_dat$S, big.mark = ",")), levels = c("1,000", "10,000"))
p_b <- ggplot(b_dat, aes(Comparator, ratio, shape = Participants)) +
  geom_hline(yintercept = 1, colour = pal[["ink"]], linewidth = 0.4, linetype = "dashed") +
  geom_point(size = 2.2, colour = pal[["blue"]], position = position_dodge(width = 0.4)) +
  scale_shape_manual(values = c("1,000" = 16, "10,000" = 17)) +
  scale_y_log10(breaks = c(0.1, 0.2, 0.5, 1), limits = c(0.1, 1.6)) +
  labs(title = "Automatic differentiation", x = NULL, y = "Speed relative to a lean\nscalar loop", tag = "b") +
  guides(shape = guide_legend(nrow = 1)) + theme_ms()

# (c) E4: graphics-processor arms over the all-core Rust loop of the same precision, 10^6 trials
e4 <- read.csv(file.path(TW, "e4_speedups.csv"), stringsAsFactors = FALSE)
e4 <- e4[e4$trials == 1e6 & grepl("gpu|cupy", e4$arm), ]
arm_lab <- c(torch_gpu_f64_eager = "Tensor\noperations", torch_gpu_f32_eager = "Tensor\noperations",
             torch_gpu_f64_compiled = "Tensor operations,\ncompiled", torch_gpu_f32_compiled = "Tensor operations,\ncompiled",
             cupy_kernel_f64 = "Hand-written\nkernel", cupy_kernel_f32 = "Hand-written\nkernel")
c_dat <- data.frame(arm = factor(arm_lab[e4$arm], levels = c("Tensor\noperations", "Tensor operations,\ncompiled", "Hand-written\nkernel")),
                    Precision = ifelse(e4$precision == "f64", "Double precision (64-bit)", "Single precision (32-bit)"), ratio = e4$speedup_vs_all_cores_rust)
c_thr <- 3
p_c <- ggplot(c_dat, aes(arm, ratio, colour = Precision)) +
  geom_hline(yintercept = 1, colour = pal[["faint"]], linewidth = 0.4) +
  geom_hline(yintercept = c_thr, colour = pal[["ink"]], linewidth = 0.4, linetype = "dashed") +
  geom_point(size = 2.2, position = position_dodge(width = 0.4)) +
  annotate("text", x = 3.45, y = c_thr * 1.2, label = "declared 3", size = 2.5, hjust = 1, colour = pal[["ink"]]) +
  scale_colour_manual(values = c("Double precision (64-bit)" = pal[["blue"]], "Single precision (32-bit)" = pal[["vermillion"]])) +
  scale_y_log10(breaks = c(1, 3, 10, 30, 100)) +
  labs(title = "Graphics processor", x = NULL, y = "Speed relative to all processor\ncores, same precision", tag = "c") +
  guides(colour = guide_legend(nrow = 2)) + theme_ms()

# (d) machine learning: ratio of the median relative errors of AUClast, records over tensor tokens, per scenario
ctr <- read.csv(file.path(ML, "table_contrasts.csv"), stringsAsFactors = FALSE)
d <- ctr[ctr$contrast == "H-E  P1 vs T1b" & ctr$endpoint == "auclast", ]
stopifnot(nrow(d) == 9)
d$ratio <- exp(d$log_ratio); d$lo_r <- exp(d$lo); d$hi_r <- exp(d$hi)
d$scen <- factor(sprintf("%s / %d", format(d$r, nsmall = 2), d$k), levels = sprintf("%s / %d", format(sort(unique(d$r)), nsmall = 2), rep(sort(unique(d$k)), each = 3)))
d$scen <- factor(sprintf("%s / %d", format(d$r, nsmall = 2), d$k), levels = rev(unique(sprintf("%s / %d", format(d[order(d$r, d$k), ]$r, nsmall = 2), d[order(d$r, d$k), ]$k))))
p_d <- ggplot(d, aes(ratio, scen)) +
  annotate("rect", xmin = 1 / 1.05, xmax = 1.05, ymin = -Inf, ymax = Inf, fill = pal[["blue"]], alpha = 0.12) +
  geom_vline(xintercept = 1, colour = pal[["ink"]], linewidth = 0.4) +
  geom_errorbar(aes(xmin = lo_r, xmax = hi_r), orientation = "y", width = 0, colour = pal[["blue"]], linewidth = 0.5) +
  geom_point(colour = pal[["blue"]], size = 1.8) +
  scale_x_continuous(limits = c(0.9, 1.1), breaks = c(0.9, 0.95, 1, 1.05, 1.1)) +
  labs(title = "Networks: tokens and records", x = "Error ratio, records over tensor tokens\n(AUClast; band = 5% equivalence)",
       y = "Inter-occasion ratio / samples", tag = "d") + theme_ms()

g_explore <- (p_a + p_b) / (p_c + p_d)
save_fig(
  "exploration-comparisons.png", g_explore, height = 7.2,
  notes = paste(
    "Comparisons of the tensor form with a matched profile-wise implementation, each against the threshold or margin set in its protocol before the run.",
    "(a) Speed of a kernel with profiles in the lanes of vector instructions over the better profile-wise kernel for one natural-gradient step (the dashed line is the declared threshold, applied to the default build).",
    "(b) Speed of batched automatic differentiation and of the library's loop over participants relative to a plain scalar loop that computes only the loss and its gradient; the dashed line marks parity.",
    "(c) Speed of a graphics processor over all cores of the processor in the same floating-point precision (double, 64-bit, and single, 32-bit; each compared with the processor loop of that precision) for one million simulated trials; the dashed line is the declared threshold.",
    "(d) Ratio of the median relative errors of AUClast between networks given records and given tensor tokens, per scenario (inter-occasion to inter-individual variability ratio / samples per profile) with 95% intervals; the band is the 5% margin of equivalence."
  ),
  abbrevs = c("AUC")
)

cat("Wrote", file.path(figures_path, c("evidence-cycle.png", "exploration-comparisons.png")), "\n")
