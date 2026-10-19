#!/usr/bin/env bash
# Runs scripts/run_benchmarks.sh on a throwaway Google Compute Engine VM and copies the raw output
# back to OUTPUTS/validation/raw-<tag>/ (the same layout as the primary run on the laptop).
# Usage (from publication/):
#   scripts/cloud_bench.sh <tag> <machine-type> <zone> <x86|arm> [replicate-tag]
#   e.g. scripts/cloud_bench.sh c4a-axion c4a-standard-4 us-central1-a arm
#        scripts/cloud_bench.sh c3-sapphire c3-standard-4 us-central1-a x86
# Environment: GCP_PROJECT (default opnca-512119), GCP_ACCOUNT (default j.prybylski@gmail.com),
#   BENCH_WORKTREE (default /Users/jprybylski/opnca-bench; must be clean, its HEAD is shipped via git archive),
#   RUSTFLAGS_EXTRA (e.g. "-C target-cpu=native" for a second, native-CPU pass; recorded in machine.txt),
#   KEEP_VM=1 to leave the VM running for inspection.
# The VM is deleted on exit, and also by Compute Engine itself after 4 h (--max-run-duration) if this script dies.
# The code is unpacked at the same absolute path as on the laptop because the terminal-sweep manifest
# (scripts/bench_terminal_sweep/Cargo.toml) names path dependencies under /Users/jprybylski/opnca-bench.
set -euo pipefail
TAG=${1:?tag}; MACHINE=${2:?machine type}; ZONE=${3:?zone}; ARCH=${4:?x86|arm}
export CLOUDSDK_CORE_PROJECT=${GCP_PROJECT:-opnca-512119}
export CLOUDSDK_CORE_ACCOUNT=${GCP_ACCOUNT:-j.prybylski@gmail.com}
export PATH=/Users/jprybylski/Downloads/google-cloud-sdk/bin:$PATH
W=${BENCH_WORKTREE:-/Users/jprybylski/opnca-bench}
RUSTC_VERSION=$(rustc --version | awk '{print $2}')
OUT=OUTPUTS/validation/raw-$TAG
VM=opnca-bench-$TAG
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
( cd scripts && tar --exclude=target -czf "$STAGE/publication-scripts.tar.gz" run_benchmarks.sh bench_terminal_sweep )

cat > "$STAGE/remote.sh" <<EOF
set -euo pipefail
exec > ~/bench.log 2>&1
sudo apt-get update -qq && sudo apt-get install -y -qq build-essential curl pkg-config >/dev/null
curl -sSf https://sh.rustup.rs | sh -s -- -y --profile minimal --default-toolchain $RUSTC_VERSION >/dev/null
. ~/.cargo/env
sudo mkdir -p /Users/jprybylski/opnca/publication && sudo chown -R \$USER /Users/jprybylski
mkdir -p $REMOTE_W && tar -xzf ~/opnca-bench.tar.gz --strip-components=1 -C $REMOTE_W
cd /Users/jprybylski/opnca/publication && mkdir -p scripts && tar -xzf ~/publication-scripts.tar.gz -C scripts
{
  echo "tag: $TAG"; echo "machine_type: $MACHINE"; echo "zone: $ZONE"; echo "rustc: \$(rustc --version)"
  echo "rustflags_extra: ${RUSTFLAGS_EXTRA:-}"; echo "worktree_commit: $(git -C "$W" rev-parse HEAD)"
  uname -a; lscpu; echo; cat /etc/os-release | head -3
} > ~/machine.txt
export RUSTFLAGS="${RUSTFLAGS_EXTRA:-}"
export RAYON_NUM_THREADS=1
BENCH_WORKTREE=$REMOTE_W bash scripts/run_benchmarks.sh ~/raw
touch ~/DONE
EOF

echo "creating $VM ($MACHINE, $ZONE)"
gcloud compute instances create "$VM" --zone="$ZONE" --machine-type="$MACHINE" "${IMAGE[@]}" \
  --boot-disk-size=60GB --boot-disk-type="$DISK" \
  --max-run-duration=4h --instance-termination-action=DELETE --quiet
for i in $(seq 1 30); do
  gcloud compute ssh "$VM" --zone="$ZONE" --quiet --command=true >/dev/null 2>&1 && break
  sleep 10
done
gcloud compute scp --zone="$ZONE" --quiet "$STAGE"/{opnca-bench.tar.gz,publication-scripts.tar.gz,remote.sh} "$VM":~/
gcloud compute ssh "$VM" --zone="$ZONE" --quiet --command='nohup bash ~/remote.sh >/dev/null 2>&1 &'
echo "running; polling every 60 s (log: ~/bench.log on the VM)"
until gcloud compute ssh "$VM" --zone="$ZONE" --quiet --command='test -e ~/DONE' >/dev/null 2>&1; do
  if gcloud compute ssh "$VM" --zone="$ZONE" --quiet --command='pgrep -f remote.sh >/dev/null' >/dev/null 2>&1; then sleep 60
  else echo "remote.sh is no longer running and no DONE marker; fetching the log"; break; fi
done
mkdir -p "$OUT"
gcloud compute scp --zone="$ZONE" --quiet --recurse "$VM":~/raw/* "$OUT"/ || true
gcloud compute scp --zone="$ZONE" --quiet "$VM":~/machine.txt "$VM":~/bench.log "$OUT"/ || true
echo "output in $OUT"
