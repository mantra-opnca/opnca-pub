# Wider-grid terminal-selection benchmark

`benches/terminal_sweep.rs` is `benches/terminal.rs` of the opnca repository with only the
size grids changed: 64 profiles with 12 to 1,536 samples (doubling), and 24 samples with 8
to 8,192 profiles. `benches/common.rs` is copied unchanged. The original grid (12 to 96
samples) is too short to show how the refit condition scales.

Run from this directory (paths in `Cargo.toml` point at a local checkout of opnca at
`/Users/jprybylski/opnca`; edit them for another location):

    cargo bench --bench terminal_sweep -- --warm-up-time 1 --measurement-time 3 --sample-size 20 --noplot > ../../OUTPUTS/validation/raw/crit_terminal_sweep.txt
    cd ../.. && python3 scripts/collect_benchmarks.py
