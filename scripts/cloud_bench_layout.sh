#!/usr/bin/env bash
# Re-runs only the layout_simd benchmark (after the fix of opnca#64: every layout times the same work) on a throwaway
# Google Compute Engine VM, one VM per run tag as in scripts/cloud_bench.sh, and replaces
# OUTPUTS/validation/raw-<tag>/crit_layout_simd.txt (the earlier file is kept as crit_layout_simd_unequal_work.txt).
# Usage (from publication/):
#   scripts/cloud_bench_layout.sh <tag> <machine-type> <zone> <x86|arm>
# Environment: GCP_PROJECT, GCP_ACCOUNT, BENCH_WORKTREE (default /Users/jprybylski/opnca-bench-layout; must be clean, its HEAD is
#   shipped), RUSTFLAGS_EXTRA (e.g. "-C target-cpu=native"), KEEP_VM=1.
# Cost guard: one VM, deleted on exit, and by Compute Engine itself after 60 minutes (--max-run-duration) if this script dies;
# the benchmark runs under `timeout 40m`.
set -euo pipefail
TAG=${1:?tag}; MACHINE=${2:?machine type}; ZONE=${3:?zone}; ARCH=${4:?x86|arm}
export CLOUDSDK_CORE_PROJECT=${GCP_PROJECT:-opnca-512119}
export CLOUDSDK_CORE_ACCOUNT=${GCP_ACCOUNT:-j.prybylski@gmail.com}
export PATH=/opt/homebrew/bin:$PATH
W=${BENCH_WORKTREE:-/Users/jprybylski/opnca-bench-layout}
RUSTC_VERSION=$(rustc --version | awk '{print $2}')
OUT=OUTPUTS/validation/raw-$TAG
VM=opnca-layout-$TAG
REMOTE_W=/Users/jprybylski/opnca-bench

[ -z "$(git -C "$W" status --porcelain)" ] || { echo "worktree $W is not clean" >&2; exit 1; }
case "$ARCH" in
  x86) IMAGE=(--image-family=debian-12 --image-project=debian-cloud) ;;
  arm) IMAGE=(--image-family=debian-12-arm64 --image-project=debian-cloud) ;;
  *) echo "arch must be x86 or arm" >&2; exit 1 ;;
esac
case "$MACHINE" in
  c4-*|c4a-*|c4d-*|n4-*) DISK=hyperdisk-balanced ;;
  *) DISK=pd-ssd ;;
esac

STAGE=$(mktemp -d)
trap '[ "${KEEP_VM:-0}" = 1 ] || gcloud compute instances delete "$VM" --zone="$ZONE" --quiet >/dev/null 2>&1 || true; rm -rf "$STAGE"' EXIT
git -C "$W" archive --prefix=opnca-bench/ HEAD | gzip > "$STAGE/opnca-bench.tar.gz"

cat > "$STAGE/remote.sh" <<EOF
set -euo pipefail
exec > ~/bench.log 2>&1
sudo apt-get update -qq && sudo apt-get install -y -qq build-essential curl pkg-config >/dev/null
curl -sSf https://sh.rustup.rs | sh -s -- -y --profile minimal --default-toolchain $RUSTC_VERSION >/dev/null
. ~/.cargo/env
sudo mkdir -p /Users/jprybylski && sudo chown -R \$USER /Users/jprybylski
mkdir -p $REMOTE_W && tar -xzf ~/opnca-bench.tar.gz --strip-components=1 -C $REMOTE_W
{
  echo "tag: $TAG"; echo "machine_type: $MACHINE"; echo "zone: $ZONE"; echo "rustc: \$(rustc --version)"
  echo "rustflags_extra: ${RUSTFLAGS_EXTRA:-}"; echo "worktree_commit: $(git -C "$W" rev-parse HEAD)"
  uname -a; lscpu; echo; cat /etc/os-release | head -3
} > ~/machine.txt
export RUSTFLAGS="${RUSTFLAGS_EXTRA:-}"
export RAYON_NUM_THREADS=1
mkdir -p ~/raw && cd $REMOTE_W
timeout 40m cargo bench -p opnca-benches --bench layout_simd -- --warm-up-time 1 --measurement-time 3 --sample-size 20 --noplot > ~/raw/crit_layout_simd.txt 2>&1
touch ~/DONE
EOF

echo "creating $VM ($MACHINE, $ZONE)"
gcloud compute instances create "$VM" --zone="$ZONE" --machine-type="$MACHINE" "${IMAGE[@]}" \
  --boot-disk-size=60GB --boot-disk-type="$DISK" \
  --max-run-duration=60m --instance-termination-action=DELETE --quiet
for i in $(seq 1 30); do
  gcloud compute ssh "$VM" --zone="$ZONE" --quiet --command=true >/dev/null 2>&1 && break
  sleep 10
done
gcloud compute scp --zone="$ZONE" --quiet "$STAGE"/{opnca-bench.tar.gz,remote.sh} "$VM":~/
gcloud compute ssh "$VM" --zone="$ZONE" --quiet --command='nohup bash ~/remote.sh >/dev/null 2>&1 &'
echo "running; polling every 60 s (log: ~/bench.log on the VM)"
until gcloud compute ssh "$VM" --zone="$ZONE" --quiet --command='test -e ~/DONE' >/dev/null 2>&1; do
  if gcloud compute ssh "$VM" --zone="$ZONE" --quiet --command='pgrep -f remote.sh >/dev/null' >/dev/null 2>&1; then sleep 60
  else echo "remote.sh is no longer running and no DONE marker; fetching the log"; break; fi
done
mkdir -p "$STAGE/back"
gcloud compute scp --zone="$ZONE" --quiet "$VM":~/raw/crit_layout_simd.txt "$VM":~/machine.txt "$VM":~/bench.log "$STAGE/back"/ || true
if [ -s "$STAGE/back/crit_layout_simd.txt" ] && grep -q "exposure_terminal" "$STAGE/back/crit_layout_simd.txt"; then
  [ -e "$OUT/crit_layout_simd_unequal_work.txt" ] || mv "$OUT/crit_layout_simd.txt" "$OUT/crit_layout_simd_unequal_work.txt"
  cp "$STAGE/back/crit_layout_simd.txt" "$OUT/crit_layout_simd.txt"
  cp "$STAGE/back/machine.txt" "$OUT/machine_layout.txt"; cp "$STAGE/back/bench.log" "$OUT/bench_layout.log"
  echo "output in $OUT"
else
  mkdir -p "$OUT-layout-failed"; cp -R "$STAGE/back/." "$OUT-layout-failed/" || true
  echo "the run did not produce the layout results; log in $OUT-layout-failed" >&2; exit 1
fi
