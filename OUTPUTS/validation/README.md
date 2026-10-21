# Measured data for Results

Everything in this directory was produced for the manuscript's Results and is read by
`scripts/results_data.R`, `scripts/01_generate_tables.R`, and `scripts/02_generate_figures.R`.

| File | Content | How it was produced |
|---|---|---|
| `raw/crit_*.txt`, `raw/terminal_memory.txt` | Raw Criterion output (and the peak-allocation test) of the primary run (current code), one file per harness (`auc`, `terminal_sweep`, `layout_simd`, `associative`, `exposure_apso`), including the `AGREEMENT` lines printed before each batch was timed | `scripts/run_benchmarks.sh`, on `/Users/jprybylski/opnca-bench` (core 0.1.4 plus commit 0f58893): `cargo bench -p opnca-benches --bench <harness> -- --warm-up-time 1 --measurement-time 3 --sample-size 20 --noplot` |
| `raw-noiseless/` | The same files from the earlier set of runs on noiseless monoexponential batches (`synthetic_batch`) | the earlier harnesses (core 0.1.4, commit c46b44c) |
| `benchmark-measurements{,-prior1,-prior2,-noiseless}.csv`, `terminal-memory{,-prior1,-prior2,-noiseless}.csv` | Tidy tables of the Criterion point estimates and confidence-interval bounds, and the peak allocation | `python3 scripts/collect_benchmarks.py` |
| `benchmark-agreement{,-prior1,-prior2}.csv` | Largest scaled difference of every comparison made before timing (109 per run) | `python3 scripts/collect_benchmarks.py` |
| `benchmark-ratios.csv` | Every ratio quoted in the manuscript, for run 1, run 2, and the noiseless batches, with the difference between runs | `python3 scripts/benchmark_facts.py` |
| `raw/validation_tests.txt`, `raw/fixtures.txt`, `raw/tobit.txt` | Output of the validation test suite, the PKNCA fixtures, and the Tobit equivalence test | `cargo test --release -p opnca-validation`; `opnca validate --fixtures validation/pknca-fixtures`; `cargo test --release -p opnca-likelihood --test pknca_tobit_equivalence` |
| `../tables/pknca-crosscheck-data.csv` | Five-participant comparison with PKNCA | `Rscript scripts/pknca_crosscheck.R` |
| `../tables/pknca-simulated-data.csv` | 300 simulated profiles analyzed by PKNCA and opnca (12 quantities) | `Rscript scripts/pknca_simulated.R` (opnca R package from branch `fix/be-exposure-policy-13`) |
| `pknca-fixture-agreement.csv` | Value of every pinned PKNCA fixture quantity, from PKNCA, the tensor engine, and the reference engine | `cargo run --release --bin fixture_agreement -- validation/pknca-fixtures` in `scripts/fixture_agreement` (runs the fixture runner with a negative tolerance; the opnca repository is not modified) |
| `tobit-agreement.csv` | Censored terminal fit and the PKNCA Tobit values on the same window | `cargo run --release --bin tobit_agreement -- validation/pknca-fixtures/censored_terminal/tobit_censored_terminal.json` in `scripts/fixture_agreement` |
| `../tables/reference-datasets-data.csv` | The 12 Theoph profiles (oral) and 6 Indometh profiles (intravenous bolus, no dose-time sample) analyzed by opnca, PKNCA, and NonCompart (12 quantities; NonCompart CL/F, Vz/F, CL, Vz divided by 1000 for units; PKNCA given its own C0 estimate for Indometh) | `Rscript scripts/reference_datasets.R` (NonCompart 0.8.4 from CRAN; opnca R interface 0.2.4) |
| `test-catalog.csv` | The 94 tests of the validation suite, grouped, with oracle and comparison | `python3 scripts/make_test_catalog.py` (compiled by reading the test sources) |
| `benchmark-summary.csv` | Statistics quoted in the text: difference between the two runs (times and ratios), the control runs, the widths of the confidence intervals, and the agreement checks | `python3 scripts/benchmark_facts.py` |
| `validation-summary.csv` | Tests passed, fixture cases, the randomized battery, the listed and unlisted tests | `python3 scripts/collect_validation.py` |
| `policy-differences.csv` | AUMClast of the linear fixture by the trapezoid on the sampled products and by the exact integral, recomputed from the stored fixture | `Rscript scripts/policy_differences.R` |
| `../facts.csv` | Every number quoted in the prose, as printed, with its source | written by `scripts/facts.R` at every render |

Environment of the reported timings: Google Compute Engine virtual machines, primary c3-standard-4 (Intel Xeon), with
c4a (Arm) and c4d (AMD) cross-checks, each run twice and once with `-C target-cpu=native` (`raw-<tag>/`), opnca core 0.1.4,
single thread, `f64`, release profile; see `platforms.csv` and Supplemental 2. The R comparisons used the opnca R
interface (0.2.4) built from `bindings/r`. The directories `raw/`, `raw-replicate/`, `raw-earlier/`, `raw-noiseless/`,
`raw-controls/` are earlier laptop runs that the manuscript no longer uses. `raw-schedule/` holds the sampling-schedule
runs (`scripts/cloud_schedule_loop.sh`) including the PKNCA/NonCompart loop timings.

These are measurements of the stated workloads on the stated machines, not general
performance laws. Rerun the harnesses and `scripts/collect_benchmarks.py` before
reporting different hardware.
