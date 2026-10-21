#| packages:
#|   - flextable
#|   - officer
#|   - jsonlite
# Table of the sampling-schedule analysis run five ways through the opnca R interface (one call with the
# profile-wise reference engine, with the tensor engine, with the tensor engine on the blocked exposure layout,
# and one tensor-engine call per profile), from OUTPUTS/validation/raw-schedule/internal_comparator.csv
# (scripts/schedule_internal_comparator.R, run on the cloud VM by scripts/cloud_schedule_internal.sh).
# Standalone so that the other tables of scripts/01_generate_tables.R are not regenerated.
#
# Run from publication/: Rscript scripts/01b_schedule_comparison_table.R

library(reportifyr)
library(flextable)
library(officer)
library(jsonlite)
stopifnot(basename(getwd()) == "publication")

config_yaml <- file.path("report", "config.yaml")
border_all <- fp_border(color = "#000000", width = 1)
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

ic <- read.csv(file.path("OUTPUTS", "validation", "raw-schedule", "internal_comparator.csv"), stringsAsFactors = FALSE)
secs <- function(ds, cond) {
  x <- ic[ic$dataset == ds & ic$condition == cond, ]
  x <- x[which.max(x$n_profiles), ]
  stopifnot(nrow(x) == 1, x$measured)          # every entry is a measured full-data-set time
  c(seconds = x$seconds, n = x$n_profiles)
}
sig2 <- function(x) { s <- formatC(signif(x, 2), digits = 2, format = "fg", flag = "#"); sub("\\.$", "", s) }

rows <- c("reference:rolling" = "Profile-wise reference engine, rolling sums, one call",
          "reference:refit"  = "Profile-wise reference engine, refitting every suffix, one call",
          "tensor"           = "Tensor engine, profile-major layout, one call",
          "tensor:blocked"   = "Tensor engine, blocked layout, one call",
          "per-profile loop" = "Tensor engine, one call per profile")
th <- sapply(names(rows), function(r) secs("Theoph", r)); sm <- sapply(names(rows), function(r) secs("Simulated", r))
n_th <- th["n", 1]; n_sm <- sm["n", 1]
stopifnot(all(th["n", ] == n_th), all(sm["n", ] == n_sm))
tbl <- data.frame(
  Computation = unname(rows),
  A = sig2(th["seconds", ]), B = sig2(sm["seconds", ]),
  C = sig2(th["seconds", ] / th["seconds", "tensor"]), D = sig2(sm["seconds", ] / sm["seconds", "tensor"]),
  check.names = FALSE, stringsAsFactors = FALSE
)
names(tbl) <- c("Computation",
                sprintf("Theoph, %s profiles (s)", format(n_th, big.mark = ",")),
                sprintf("Simulated, %s profiles (s)", format(n_sm, big.mark = ",")),
                "Theoph, relative to the profile-major tensor call", "Simulated, relative to the profile-major tensor call")
ft <- style_ft(flextable(tbl)) |> align(j = 2:5, align = "center", part = "all")

save_rds_with_metadata(
  object = ft,
  file = file.path("OUTPUTS", "tables", "schedule-comparison.rds"),
  config_yaml = config_yaml,
  meta_notes = paste(
    "Time of the sampling-schedule analysis (median of repeated calls; the loop over profiles once) through the opnca",
    "R interface on a Google Cloud virtual machine, one thread, f64: the profile-wise reference engine, the tensor engine",
    "on the profile-major and blocked exposure layouts, and one tensor-engine call per profile. Supplemental 2."
  )
)
cat("Wrote OUTPUTS/tables/schedule-comparison.rds\n")
print(tbl)
