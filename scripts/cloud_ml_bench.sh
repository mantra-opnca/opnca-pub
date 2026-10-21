#!/usr/bin/env bash
# Efficiency benchmark of the ML data-form experiment (scripts/ml_data_form/bench_throughput.py, PROTOCOL.md: H-X and the
# secondary efficiency endpoints) on a throwaway Google Compute Engine VM, so that the timings come from a quiet machine like
# the other timings. The VM builds the opnca CLI from the main branch of /Users/jprybylski/opnca, installs CPU PyTorch in its
# own environment, runs the tests of the project and then the benchmark, and the script copies
# OUTPUTS/ml/throughput.json (+ machine and run logs under OUTPUTS/ml/) back.
# Needs OUTPUTS/ml/scenario_r0.5_k4.json (the tuned configurations of the full run) in the publication directory.
# Usage (from publication/):  scripts/cloud_ml_bench.sh [machine-type] [zone ...]
#   e.g. scripts/cloud_ml_bench.sh c3-standard-4 us-central1-a us-central1-b
# Environment: GCP_PROJECT (default opnca-512119), GCP_ACCOUNT (default j.prybylski@gmail.com),
#   OPNCA_REPO (default /Users/jprybylski/opnca; its committed HEAD is shipped), KEEP_VM=1 to leave the VM running.
# Cost guard: one VM, a 40 GB disk, no static address; the VM is deleted on exit, and Compute Engine deletes it itself after
# 60 minutes (--max-run-duration) if this script dies; the work on the VM runs under `timeout 45m`. The script ends by listing
# instances, disks and addresses and fails if anything is left.
set -euo pipefail
MACHINE=${1:-c3-standard-4}; shift || true
ZONES=("$@"); [ ${#ZONES[@]} -gt 0 ] || ZONES=(us-central1-a)
export CLOUDSDK_CORE_PROJECT=${GCP_PROJECT:-opnca-512119}
export CLOUDSDK_CORE_ACCOUNT=${GCP_ACCOUNT:-j.prybylski@gmail.com}
export CLOUDSDK_CORE_DISABLE_PROMPTS=1
export PATH=/opt/homebrew/bin:$PATH
REPO=${OPNCA_REPO:-/Users/jprybylski/opnca}
RUSTC_VERSION=$(rustc --version | awk '{print $2}')
VM=opnca-mlbench-$(date +%H%M%S)

[ "$(basename "$PWD")" = publication ] || { echo "run from publication/" >&2; exit 1; }
[ -e OUTPUTS/ml/scenario_r0.5_k4.json ] || { echo "OUTPUTS/ml/scenario_r0.5_k4.json is missing (run the full simulated run first)" >&2; exit 1; }
OPNCA_COMMIT=$(git -C "$REPO" rev-parse HEAD)
STAGE=$(mktemp -d)
ZONE=
trap '[ "${KEEP_VM:-0}" = 1 ] || { [ -z "$ZONE" ] || gcloud compute instances delete "$VM" --zone="$ZONE" --quiet >/dev/null 2>&1 || true; }; rm -rf "$STAGE"' EXIT

git -C "$REPO" archive --prefix=opnca/ HEAD | gzip > "$STAGE/opnca.tar.gz"
tar --exclude=.venv --exclude=work --exclude=__pycache__ --exclude='*.pyc' -czf "$STAGE/mldf.tar.gz" -C scripts ml_data_form
cp OUTPUTS/ml/scenario_r0.5_k4.json "$STAGE/"

for z in "${ZONES[@]}"; do
  echo "creating $VM ($MACHINE, $z)"
  if gcloud compute instances create "$VM" --zone="$z" --machine-type="$MACHINE" \
       --image-family=debian-12 --image-project=debian-cloud \
       --boot-disk-size=40GB --boot-disk-type=pd-ssd \
       --max-run-duration=60m --instance-termination-action=DELETE --quiet; then
    ZONE=$z; break
  fi
done
[ -n "$ZONE" ] || { echo "no zone had capacity" >&2; exit 1; }

cat > "$STAGE/remote.sh" <<EOF
set -euo pipefail
exec > ~/run.log 2>&1
sudo apt-get update -qq && sudo apt-get install -y -qq build-essential curl pkg-config >/dev/null
curl -sSf https://sh.rustup.rs | sh -s -- -y --profile minimal --default-toolchain $RUSTC_VERSION >/dev/null
. ~/.cargo/env
curl -LsSf https://astral.sh/uv/install.sh | sh >/dev/null
export PATH=\$HOME/.local/bin:\$PATH
mkdir -p ~/opnca ~/publication/scripts ~/publication/OUTPUTS/ml
tar -xzf ~/opnca.tar.gz --strip-components=1 -C ~/opnca
tar -xzf ~/mldf.tar.gz -C ~/publication/scripts
cp ~/scenario_r0.5_k4.json ~/publication/OUTPUTS/ml/
start=\$(date +%s)
( cd ~/opnca && CARGO_BUILD_JOBS=4 cargo build --release -p opnca-cli )
echo "cli build seconds: \$((\$(date +%s) - start))"
cd ~/publication/scripts/ml_data_form
uv venv .venv --python 3.12
uv pip install --python .venv/bin/python torch --index-url https://download.pytorch.org/whl/cpu
uv pip install --python .venv/bin/python numpy scipy pandas pytest hatchling
uv pip install --python .venv/bin/python --no-build-isolation -e .
export OPNCA_BIN=\$HOME/opnca/target/release/opnca
{
  echo "machine_type: $MACHINE"; echo "zone: $ZONE"; echo "date: \$(date -u +%FT%TZ)"
  echo "opnca commit: $OPNCA_COMMIT"; echo "rustc: \$(rustc --version)"
  .venv/bin/python -c "import torch, numpy; print('torch', torch.__version__, 'numpy', numpy.__version__, 'threads', torch.get_num_threads())"
  uname -a; lscpu; echo; head -3 /etc/os-release
} > ~/machine.txt
timeout 45m .venv/bin/python -m pytest -q
timeout 45m .venv/bin/python bench_throughput.py
cp ~/publication/OUTPUTS/ml/throughput.json ~/throughput.json
echo "total seconds: \$((\$(date +%s) - start))"
touch ~/DONE
EOF

for i in $(seq 1 30); do
  gcloud compute ssh "$VM" --zone="$ZONE" --quiet --command=true >/dev/null 2>&1 && break
  sleep 10
done
gcloud compute scp --zone="$ZONE" --quiet "$STAGE"/opnca.tar.gz "$STAGE"/mldf.tar.gz "$STAGE"/scenario_r0.5_k4.json "$STAGE"/remote.sh "$VM":~/
gcloud compute ssh "$VM" --zone="$ZONE" --quiet --command='nohup bash ~/remote.sh >/dev/null 2>&1 &'
echo "running; polling every 30 s for at most 55 minutes (log: ~/run.log on the VM)"
done_flag=0
for i in $(seq 1 110); do
  if gcloud compute ssh "$VM" --zone="$ZONE" --quiet --command='test -e ~/DONE' >/dev/null 2>&1; then done_flag=1; break; fi
  gcloud compute ssh "$VM" --zone="$ZONE" --quiet --command='pgrep -f remote.sh >/dev/null' >/dev/null 2>&1 \
    || { echo "remote.sh is no longer running and no DONE marker"; break; }
  sleep 30
done

mkdir -p "$STAGE/back"
gcloud compute scp --zone="$ZONE" --quiet "$VM":~/throughput.json "$VM":~/machine.txt "$VM":~/run.log "$STAGE/back"/ || true
if [ "$done_flag" = 1 ] && [ -e "$STAGE/back/throughput.json" ]; then
  cp "$STAGE/back/throughput.json" OUTPUTS/ml/throughput.json
  cp "$STAGE/back/machine.txt" OUTPUTS/ml/throughput_machine.txt; cp "$STAGE/back/run.log" OUTPUTS/ml/throughput_run.log
  echo "output in OUTPUTS/ml"
else
  mkdir -p OUTPUTS/ml/throughput-failed; cp -R "$STAGE/back/." OUTPUTS/ml/throughput-failed/ || true
  echo "the run did not finish; log copied to OUTPUTS/ml/throughput-failed" >&2
fi

gcloud compute instances delete "$VM" --zone="$ZONE" --quiet >/dev/null 2>&1 || true
ZONE=
left=$( { gcloud compute instances list --format='value(name)'; gcloud compute disks list --format='value(name)'; gcloud compute addresses list --format='value(name)'; } 2>&1 )
if [ -n "$left" ]; then echo "RESOURCES LEFT IN THE PROJECT:" >&2; echo "$left" >&2; exit 1; fi
echo "no instances, disks or addresses left"
[ "$done_flag" = 1 ]
