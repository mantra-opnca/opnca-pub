#!/usr/bin/env bash
# Reruns every timing benchmark that feeds the manuscript, on the benchmark worktree
# (opnca core 0.1.4 plus the realistic-batch harness commit) at /Users/jprybylski/opnca-bench.
# Output: OUTPUTS/validation/raw/crit_*.txt (stdout of Criterion, including the AGREEMENT
# lines printed before each batch is timed) and raw/terminal_memory.txt.
# Usage: [BENCH_WORKTREE=<opnca checkout>] [SKIP_SWEEP=1] scripts/run_benchmarks.sh [output directory; default OUTPUTS/validation/raw]
# (the terminal sweep always builds against the path dependencies of scripts/bench_terminal_sweep/Cargo.toml)
# Run from publication/. Quiet machine, one thread, release profile.
set -euo pipefail
W=${BENCH_WORKTREE:-/Users/jprybylski/opnca-bench}
RAW=${1:-OUTPUTS/validation/raw}
FLAGS="--warm-up-time 1 --measurement-time 3 --sample-size 20 --noplot"
mkdir -p "$RAW"
( cd "$W" && cargo test --release -p opnca-tensor-engine --test terminal_memory -- --nocapture ) > "$RAW/terminal_memory.txt" 2>&1
echo "memory done"
for h in auc layout_simd exposure_apso associative; do
  ( cd "$W" && cargo bench -p opnca-benches --bench "$h" -- $FLAGS ) > "$RAW/crit_$h.txt" 2>&1
  echo "$h done"
done
if [ "${SKIP_SWEEP:-0}" != "1" ]; then
  ( cd scripts/bench_terminal_sweep && cargo bench --bench terminal_sweep -- $FLAGS ) > "$RAW/crit_terminal_sweep.txt" 2>&1
  echo "terminal_sweep done"
fi
