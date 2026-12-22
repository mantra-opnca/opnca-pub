#!/usr/bin/env Rscript
# Renders manuscript.qmd end to end via quartifyr's two-pass shell/fill
# pipeline: quartifyr::render_report() runs Quarto (Pass 1, producing a
# "shell" docx with unresolved `{rpfy}:` magic strings still literally
# present as text -- see sections/03_results.qmd's header comment), then
# hands that shell to reportifyr::build_report() (Pass 2, actually the
# literal function this script exists to exercise) to fill in the
# flextable/ggplot2 table and figure artifacts from OUTPUTS/ and insert
# their footnotes, and (for `--final`) reportifyr::finalize_document() on
# top of that.
#
# Run via: ir run scripts/03_render_report.R [-- --final]
# (quartifyr/reportifyr load from the ambient R library, same as
# scripts/01_generate_tables.R/02_generate_figures.R -- no #| packages:
# frontmatter is needed here since this script declares no CRAN
# dependencies of its own.)
#
# Prerequisite: scripts/01_generate_tables.R and scripts/02_generate_figures.R
# must have already been run (populating OUTPUTS/tables/ and
# OUTPUTS/figures/) -- reportifyr::build_report() reads those directories,
# it doesn't generate them.

args <- commandArgs(trailingOnly = TRUE)
status <- if ("--final" %in% args) "final" else "draft"

this_file <- sub("^--file=", "", grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE))
project_dir <- if (length(this_file) > 0) dirname(dirname(normalizePath(this_file))) else getwd()

library(quartifyr)

# No measurement may be typed into the prose: every number is pulled from the data by
# scripts/facts.R (see scripts/check_numbers.py and scripts/number_allowlist.csv).
check <- function(...) {
  status <- system2("python3", c(shQuote(file.path(project_dir, "scripts", "check_numbers.py")), ...))
  if (!identical(status, 0L)) stop("scripts/check_numbers.py failed; see the list above.", call. = FALSE)
}
check()

result <- render_report(
  shell_qmd = file.path(project_dir, "manuscript.qmd"),
  status = status
)

cat("shell: ", result$shell, "\n", sep = "")
cat("draft: ", result$draft, "\n", sep = "")
if (!is.null(result$final)) {
  cat("final: ", result$final, "\n", sep = "")
  # finalize_document() can leave a bookmarkStart without its end (duplicate
  # bookmark ids in the draft), which Word may refuse to open.
  system2("python3", c(shQuote(file.path(project_dir, "scripts", "repair_docx_bookmarks.py")),
                       shQuote(result$final)))
  check(shQuote(result$final))
  # Submission copy: the final docx without reportifyr's source lines, "Notes:"
  # labels and empty abbreviation lists.
  cleaned <- system2("python3", c(shQuote(file.path(project_dir, "scripts", "clean_submission.py")),
                                  shQuote(result$final)))
  if (!identical(cleaned, 0L)) stop("scripts/clean_submission.py failed; see above.", call. = FALSE)
  check(shQuote(file.path(dirname(result$final), "manuscript-submission.docx")))

  # AAPS Open also wants each figure as its own file, numbered in the order of first citation.
  # The order is read from the `{rpfy}:<name>.png` lines of the sections, in include order.
  sections <- file.path(project_dir, "sections", sort(list.files(file.path(project_dir, "sections"), "\\.qmd$")))
  pngs <- unique(unlist(lapply(sections, function(f) {
    sub("^\\{rpfy\\}:", "", grep("^\\{rpfy\\}:.*\\.png$", readLines(f, warn = FALSE), value = TRUE))
  })))
  upload <- file.path(dirname(result$final), "upload")
  unlink(upload, recursive = TRUE)
  dir.create(upload)
  for (i in seq_along(pngs)) {
    ok <- file.copy(file.path(project_dir, "OUTPUTS", "figures", pngs[i]), file.path(upload, sprintf("Fig%d.png", i)))
    if (!ok) stop("could not copy figure ", pngs[i], call. = FALSE)
    cat(sprintf("Fig%d.png <- %s\n", i, pngs[i]))
  }
}
