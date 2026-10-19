#!/usr/bin/env bash
# Rebuilds every tidy data file that the prose is computed from (scripts/facts.R reads them).
# Run from publication/ after new raw outputs are in OUTPUTS/validation/raw*/ (scripts/run_benchmarks.sh
# for the timings; the validation commands of Supplemental 3 for the test logs), with the R library
# that has the installed opnca R package on R_LIBS.
#   1. raw Criterion and memory output  ->  benchmark-measurements*.csv, benchmark-agreement*.csv, benchmark-controls.csv
#   2. the measurements                 ->  benchmark-ratios.csv, benchmark-summary.csv
#      the runs on other machines       ->  platforms.csv, benchmark-platform-ratios.csv, benchmark-platform-summary.csv
#   3. the validation logs and catalog  ->  validation-summary.csv
#   4. the stored PKNCA fixture         ->  policy-differences.csv
# Then: Rscript scripts/01_generate_tables.R; Rscript scripts/02_generate_figures.R; Rscript scripts/03_render_report.R --final
set -euo pipefail
python3 scripts/collect_benchmarks.py
python3 scripts/benchmark_facts.py > /dev/null
python3 scripts/collect_platforms.py > /dev/null     # runs on other machines: raw-<tag>/ from scripts/cloud_bench.sh
python3 scripts/collect_validation.py > /dev/null
Rscript scripts/policy_differences.R > /dev/null
echo "data files rebuilt"
