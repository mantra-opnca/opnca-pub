# Shared loader for the measured data behind the Results tables and figures.
# Sourced by scripts/01_generate_tables.R and scripts/02_generate_figures.R.
#
# Everything here comes from OUTPUTS/validation/, which is produced by:
#   - Criterion runs of the opnca benchmark harnesses (raw text in
#     OUTPUTS/validation/raw/crit_*.txt, parsed by scripts/collect_benchmarks.py
#     into benchmark-measurements.csv);
#   - the statistical validation example (power_type1_validation.json,
#     decision_concordance_report.json);
#   - the peak-allocation test (terminal-memory.csv).
# See OUTPUTS/validation/README.md for the environment, commit, and commands.

bench <- read.csv(file.path("OUTPUTS", "validation", "benchmark-measurements.csv"),
                  stringsAsFactors = FALSE)

# Mean time (microseconds) of one benchmark: harness / group / condition / size.
bm <- function(harness, group, condition, size) {
  v <- bench$mean_us[bench$harness == harness & bench$group == group &
                       bench$condition == condition & bench$size == as.character(size)]
  stopifnot(length(v) == 1)
  v
}

# Mean and confidence-interval bounds (microseconds) of one benchmark.
bmx <- function(harness, group, condition, size) {
  r <- bench[bench$harness == harness & bench$group == group &
               bench$condition == condition & bench$size == as.character(size), ]
  stopifnot(nrow(r) == 1)
  c(mean = r$mean_us, low = r$low_us, high = r$high_us)
}
