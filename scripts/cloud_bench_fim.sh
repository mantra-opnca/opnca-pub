#!/usr/bin/env bash
# Runs benches/fim_kernel.rs (tensor_win/PROTOCOL.md, E2) on a throwaway Google Compute Engine VM, twice (default target, and
# -C target-cpu=native), and copies the Criterion outputs to OUTPUTS/tensor_win/raw-fim/.
# The committed HEAD of the opnca repository is shipped (the benchmark assertions of agreement run before timing).
# Usage (from publication/):  scripts/cloud_bench_audit.sh [machine-type] [zone ...]
# Environment: GCP_PROJECT (default opnca-512119), GCP_ACCOUNT (default j.prybylski@gmail.com), OPNCA_REPO (default
#   /Users/jprybylski/opnca), KEEP_VM=1 to leave the VM running.
# Cost guard: one VM, deleted on exit, and by Compute Engine after 60 minutes (--max-run-duration); the work runs under
# `timeout 40m`; the script ends by listing instances, disks and addresses and fails if anything is left.
set -euo pipefail
MACHINE=${1:-c3-standard-4}; shift || true
ZONES=("$@"); [ ${#ZONES[@]} -gt 0 ] || ZONES=(us-central1-a)
export CLOUDSDK_CORE_PROJECT=${GCP_PROJECT:-opnca-512119}
export CLOUDSDK_CORE_ACCOUNT=${GCP_ACCOUNT:-j.prybylski@gmail.com}
export CLOUDSDK_CORE_DISABLE_PROMPTS=1
export PATH=/opt/homebrew/bin:$PATH
REPO=${OPNCA_REPO:-/Users/jprybylski/opnca}
RUSTC_VERSION=$(rustc --version | awk '{print $2}')
VM=opnca-fim-$(date +%H%M%S)
OUT=OUTPUTS/tensor_win/raw-fim
[ "$(basename "$PWD")" = publication ] || { echo "run from publication/" >&2; exit 1; }
[ -z "$(git -C "$REPO" status --porcelain -- . ':!publication')" ] || { echo "$REPO has uncommitted changes (HEAD is what is shipped)" >&2; exit 1; }

STAGE=$(mktemp -d); ZONE=
trap '[ "${KEEP_VM:-0}" = 1 ] || { [ -z "$ZONE" ] || gcloud compute instances delete "$VM" --zone="$ZONE" --quiet >/dev/null 2>&1 || true; }; rm -rf "$STAGE"' EXIT
git -C "$REPO" archive --prefix=opnca/ HEAD | gzip > "$STAGE/opnca.tar.gz"

for z in "${ZONES[@]}"; do
  echo "creating $VM ($MACHINE, $z)"
  if gcloud compute instances create "$VM" --zone="$z" --machine-type="$MACHINE" \
       --image-family=debian-12 --image-project=debian-cloud --boot-disk-size=60GB --boot-disk-type=pd-ssd \
       --max-run-duration=60m --instance-termination-action=DELETE --quiet; then ZONE=$z; break; fi
done
[ -n "$ZONE" ] || { echo "no zone had capacity" >&2; exit 1; }

cat > "$STAGE/remote.sh" <<EOF
set -euo pipefail
exec > ~/bench.log 2>&1
sudo apt-get update -qq && sudo apt-get install -y -qq build-essential curl pkg-config >/dev/null
curl -sSf https://sh.rustup.rs | sh -s -- -y --profile minimal --default-toolchain $RUSTC_VERSION >/dev/null
. ~/.cargo/env
mkdir -p ~/opnca && tar -xzf ~/opnca.tar.gz --strip-components=1 -C ~/opnca
{ echo "machine_type: $MACHINE"; echo "zone: $ZONE"; echo "date: \$(date -u +%FT%TZ)"; echo "opnca commit: $(git -C "$REPO" rev-parse HEAD)"
  echo "rustc: \$(rustc --version)"; uname -a; lscpu; echo; head -3 /etc/os-release; } > ~/machine.txt
export RAYON_NUM_THREADS=1
mkdir -p ~/raw && cd ~/opnca
export RUSTFLAGS=""
timeout 40m cargo bench -p opnca-benches --bench fim_kernel -- --warm-up-time 1 --measurement-time 5 --sample-size 10 --noplot > ~/raw/crit_fim_kernel_default.txt 2>&1
export RUSTFLAGS="-C target-cpu=native"
timeout 40m cargo bench -p opnca-benches --bench fim_kernel -- --warm-up-time 1 --measurement-time 5 --sample-size 10 --noplot > ~/raw/crit_fim_kernel_native.txt 2>&1
touch ~/DONE
EOF

for i in $(seq 1 30); do gcloud compute ssh "$VM" --zone="$ZONE" --quiet --command=true >/dev/null 2>&1 && break; sleep 10; done
gcloud compute scp --zone="$ZONE" --quiet "$STAGE"/opnca.tar.gz "$STAGE"/remote.sh "$VM":~/
gcloud compute ssh "$VM" --zone="$ZONE" --quiet --command='nohup bash ~/remote.sh >/dev/null 2>&1 &'
echo "running; polling every 30 s for at most 55 minutes (log: ~/bench.log on the VM)"
done_flag=0
for i in $(seq 1 110); do
  if gcloud compute ssh "$VM" --zone="$ZONE" --quiet --command='test -e ~/DONE' >/dev/null 2>&1; then done_flag=1; break; fi
  gcloud compute ssh "$VM" --zone="$ZONE" --quiet --command='pgrep -f '[r]emote.sh' >/dev/null' >/dev/null 2>&1 \
    || { echo "remote.sh is no longer running and no DONE marker"; break; }
  sleep 30
done

mkdir -p "$STAGE/back" "$OUT"
gcloud compute scp --zone="$ZONE" --quiet "$VM":~/raw/crit_*.txt "$VM":~/machine.txt "$VM":~/bench.log "$STAGE/back"/ || true
cp "$STAGE"/back/crit_*.txt "$OUT"/ 2>/dev/null || true
cp "$STAGE/back/machine.txt" "$OUT/machine.txt" 2>/dev/null || true; cp "$STAGE/back/bench.log" "$OUT/bench.log" 2>/dev/null || true
gcloud compute instances delete "$VM" --zone="$ZONE" --quiet >/dev/null 2>&1 || true
ZONE=
left=$( { gcloud compute instances list --format='value(name)'; gcloud compute disks list --format='value(name)'; gcloud compute addresses list --format='value(name)'; } 2>&1 )
if [ -n "$left" ]; then echo "RESOURCES LEFT IN THE PROJECT:" >&2; echo "$left" >&2; exit 1; fi
echo "no instances, disks or addresses left; output in $OUT"
[ "$done_flag" = 1 ]
