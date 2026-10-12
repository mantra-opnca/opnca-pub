# Measured data for Results

Everything in this directory was produced for the manuscript's Results and is read by
`scripts/results_data.R`, `scripts/01_generate_tables.R`, and `scripts/02_generate_figures.R`.

| File | Content | How it was produced |
|---|---|---|
| `raw/crit_*.txt` | Raw Criterion output, one file per harness (`auc`, `terminal`, `layout_simd`, `associative`, `exposure_apso`, `simulation_resident`) | `cargo bench -p opnca-benches --bench <harness> -- --warm-up-time 1 --measurement-time 3 --sample-size 20 --noplot` (`--sample-size 10` for `simulation_resident`) |
| `benchmark-measurements.csv` | Tidy table of the Criterion point estimates and confidence-interval bounds | `python3 scripts/collect_benchmarks.py` |
| `terminal-memory.csv`, `raw/terminal_memory.txt` | Peak allocation of eager versus staged terminal selection (512 profiles, 96 samples) | `cargo test --release -p opnca-tensor-engine --test terminal_memory -- --nocapture` |
| `power_type1_validation.json`, `decision_concordance_report.json` | Operating characteristics and decision concordance (500 trials per condition) | `cargo run --release --example run_statistical_validation -p opnca-validation` (seeded) |
| `raw/validation_tests.txt`, `raw/fixtures.txt`, `raw/tobit.txt` | Output of the validation test suite, the PKNCA fixtures, and the Tobit equivalence test | `cargo test --release -p opnca-validation`; `opnca validate --fixtures validation/pknca-fixtures`; `cargo test --release -p opnca-likelihood --test pknca_tobit_equivalence` |
| `../tables/pknca-crosscheck-data.csv` | Five-participant comparison with PKNCA | `Rscript scripts/pknca_crosscheck.R` |
| `../tables/pknca-simulated-data.csv` | 300 simulated profiles analyzed by PKNCA and opnca (12 quantities) | `Rscript scripts/pknca_simulated.R` (opnca R package from branch `fix/be-exposure-policy-13`) |
| `pknca-fixture-agreement.csv` | Value of every pinned PKNCA fixture quantity, from PKNCA, the tensor engine, and the reference engine | `cargo run --release --bin fixture_agreement -- validation/pknca-fixtures` in `scripts/fixture_agreement` (runs the fixture runner with a negative tolerance; the opnca repository is not modified) |
| `tobit-agreement.csv` | Censored terminal fit and the PKNCA Tobit values on the same window | `cargo run --release --bin tobit_agreement -- validation/pknca-fixtures/censored_terminal/tobit_censored_terminal.json` in `scripts/fixture_agreement` |
| `../tables/reference-datasets-data.csv` | The 12 Theoph profiles analyzed by opnca, PKNCA, and NonCompart (12 quantities; NonCompart CL/F and Vz/F divided by 1000 for units) | `Rscript scripts/reference_datasets.R` (NonCompart 0.8.4 from CRAN) |
| `../tables/reference-datasets-indometh.csv` | AUClast of the 6 Indometh profiles (intravenous bolus, no time-zero sample) from opnca and NonCompart | `Rscript scripts/reference_datasets.R` |
| `test-catalog.csv` | The 83 tests of the validation suite, grouped, with oracle and comparison | `python3 scripts/make_test_catalog.py` (compiled by reading the sources at commit `c46b44c`) |

Environment: Apple M4 Pro (48 GB), rustc 1.98.0, opnca core 0.1.4 at commit `c46b44c`
(R package opnca-r branch `fix/be-exposure-policy-13`, version 0.2.3, built to a temporary library for
the bioequivalence example and used for the R comparisons), single thread, `f64`, release profile. Measured 2026-10-12.

These are development-machine measurements of the stated workloads, not general
performance laws. Rerun the harnesses and `scripts/collect_benchmarks.py` before
reporting different hardware.
