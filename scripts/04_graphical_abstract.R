#| packages:
#|   - ragg
# AAPS Open graphical abstract, separate from the numbered manuscript figures.
# AAPS Open asks for a 2:1 image (8 x 4 cm at 100%) that stays informative on reduction,
# with a short title and a description of about 50 words (written to description.txt).
# Run from publication/ with Rscript scripts/04_graphical_abstract.R
# Illustrative Theoph observations and algorithm diagrams only, no benchmark values.
library(grid)
stopifnot(basename(getwd()) == "publication")
out_dir <- file.path("OUTPUTS", "graphical_abstract")
dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)

# Draw directly in points with the origin at bottom left. The drawing keeps its 7.8 x 3 inch
# coordinates (H0); the page is 7.8 x 3.9 inches (2:1), and the extra height below the drawing
# (y from -DY to 0) holds the findings in larger type.
W <- 7.8 * 72
H <- W / 2
H0 <- 3 * 72
DY <- H - H0
ink <- "#162E40"
muted <- "#435D6E"
blue <- "#00689E"
rust <- "#B8460C"
rule <- "#B3C6CF"

label <- function(x, y, s, size = 9, col = ink, bold = FALSE, align = "left", angle = 0) {
  grid.text(s, x, y, default.units = "native", just = c(align, "centre"), rot = angle,
            gp = gpar(fontfamily = "Arial", fontsize = size, col = col,
                      fontface = if (bold) "bold" else "plain"))
}
line <- function(x, y, x1, y1, col = rule, width = 0.8) {
  grid.segments(x, y, x1, y1, default.units = "native",
                gp = gpar(col = col, lwd = width, lineend = "butt"))
}
dot <- function(x, y, r, fill, border = "white") {
  grid.circle(x, y, r, default.units = "native", gp = gpar(fill = fill, col = border, lwd = 0.7))
}

# The same observations appear twice. Curves use elapsed time, while columns
# index samples in collection order, since actual times vary among subjects.
profiles <- split(datasets::Theoph, as.integer(as.character(datasets::Theoph$Subject)))
stopifnot(all(vapply(profiles, function(p) !is.unsorted(p$Time), logical(1))))
C <- t(vapply(profiles, function(p) p$conc, numeric(11)))
draw_profiles <- function() {
  label(88, 160, "Theophylline profiles", 9, ink, TRUE, "centre")
  label(221, 160, "Concentration tensor", 9, ink, TRUE, "centre")
  line(29, 60, 29, 149, muted)
  line(29, 60, 154, 60, muted)
  label(17, 104, "Concentration", 8, muted, align = "centre", angle = 90)
  label(91, 50, "Time after dose", 8, muted, align = "centre")
  for (i in rev(seq_along(profiles))) {
    p <- profiles[[i]]
    x <- 29 + 124 * p$Time / max(datasets::Theoph$Time)
    y <- 60 + 86 * p$conc / max(C)
    focus <- i == 1
    grid.lines(x, y, default.units = "native",
               gp = gpar(col = if (focus) rust else "#6597B3", lwd = if (focus) 2 else 0.85))
    if (focus) dot(x, y, 1.95, rust)
  }

  cell <- 7
  cells <- which(is.finite(C), arr.ind = TRUE)
  shades <- colorRampPalette(c("#EDF6FA", "#7BC1DC", "#1478A6", "#073654"))(256)
  grid.rect(186 + cell * (cells[, 2] - 1), 143 - cell * (cells[, 1] - 1),
            cell - 0.45, cell - 0.45, default.units = "native",
            gp = gpar(col = NA, fill = shades[1 + round(255 * C[cells] / max(C))]))
  grid.rect(221, 143, 78, 8, default.units = "native",
            gp = gpar(col = rust, lwd = 1.8, fill = NA))
  label(174, 104, "Subjects", 8, muted, align = "centre", angle = 90)
  label(221, 50, "Sample order", 8, muted, align = "centre")
}

# Each row is one candidate terminal regression, starting with the last
# three samples. The bar represents the previous window's sufficient statistics.
draw_windows <- function() {
  for (reuse in c(FALSE, TRUE)) {
    centre <- if (reuse) 488 else 353
    label(centre, 160, if (reuse) "Update the sums" else "Refit each terminal window",
          9, ink, TRUE, "centre")
    x <- centre + (-3:3) * 15
    for (n in 3:7) {
      y <- 141 - (n - 3) * 18
      start <- 8 - n
      line(x[1], y, x[7], y, "#D3DFE4")
      read <- start:7
      if (reuse && n > 3) {
        line(x[start + 1] - 3, y, x[7] + 3, y, blue, 7)
        read <- start
      }
      dot(x[read], y, 3.4, rust)
    }
  }
  dot(307, 50, 3.4, rust)
  label(315, 50, "Sample read", 8, muted)
  line(403, 50, 422, 50, blue, 7)
  label(428, 50, "Sums from previous window", 8, muted)
}

draw <- function() {
  grid.newpage()
  pushViewport(viewport(xscale = c(0, W), yscale = c(-DY, H0)))
  label(W / 2, 197, "An agent-assisted comparison of profile-wise and tensor methods for noncompartmental analysis",
        11, ink, TRUE, "centre")
  line(12, 181, W - 12, 181)
  line(278, 169, 278, -DY + 14)
  draw_profiles()
  draw_windows()
  findings <- function(x, lines) {
    for (k in seq_along(lines)) label(x, 22 - 17 * (k - 1), lines[k], 11.5)
  }
  findings(12, c("Processing profiles as a tensor was not",
                 "consistently faster than processing them one",
                 "at a time. Estimates agreed with established",
                 "tools under matching NCA conventions."))
  findings(292, c("In both engines, reusing sums reduced the",
                  "work of selecting the terminal slope. Time",
                  "savings were substantial only for synthetic",
                  "profiles far longer than those seen in practice."))
  popViewport()
}

render <- function(ext, dpi, device, ...) {
  path <- file.path(out_dir, paste0("graphical-abstract.", ext))
  device(path, width = W / 72, height = H / 72, units = "in", res = dpi, background = "white", ...)
  on.exit(dev.off())
  draw()
  message("Wrote ", path)
}
render("tiff", 600, ragg::agg_tiff, compression = "lzw")
render("png", 300, ragg::agg_png)

writeLines(c(
  "Title: Tensor and profile-wise noncompartmental analysis compared with coding agents",
  "",
  paste("Description: Concentrations and actual sampling times arranged as a tensor allow a whole",
        "batch of profiles to be analyzed in one call. Two engines written with coding agents agreed",
        "with established tools under matching conventions. Reusing sums made terminal-slope selection",
        "linear in the number of samples, but tensor execution was not consistently faster.")
), file.path(out_dir, "description.txt"))
message("Wrote ", file.path(out_dir, "description.txt"))
