#!/usr/bin/env bash
# Like cloud_schedule.sh, with a tighter cost cap, and the VM also runs scripts/pknca_loop_timing.R (the same
# workload through PKNCA and NonCompart, as a labelled practical aside) after scripts/sampling_schedules.R.
# Copies the output back to OUTPUTS/ (tables/sampling-schedules-data.csv and validation/raw-schedule/,
# including loop_timing.csv and loop_agreement.csv).
# Usage (from publication/):
#   scripts/cloud_schedule_loop.sh [machine-type] [zone ...]
#   e.g. scripts/cloud_schedule_loop.sh c3-standard-4 us-central1-a us-central1-b
# Zones are tried in order if one has no capacity. Defaults: c3-standard-4 (the primary processor of the
# timing runs) in us-central1-a.
# Environment: GCP_PROJECT (default opnca-512119), GCP_ACCOUNT (default j.prybylski@gmail.com),
#   OPNCA_R (default /Users/jprybylski/opnca/bindings/r; must be a clean git checkout, its HEAD is shipped),
#   KEEP_VM=1 to leave the VM running for inspection.
# Cost guard: one VM, a 30 GB disk, no static address; the VM is deleted on exit, and Compute Engine deletes it
# itself after 60 minutes (--max-run-duration) if this script dies. On the VM the R work runs under
# `timeout 40m`, and pknca_loop_timing.R times subsets of 50, 200, and 1000 profiles and runs a full data set
# only if it is predicted to take at most 5 minutes (otherwise it extrapolates). The script ends by listing instances, disks
# and addresses and fails if anything is left.
set -euo pipefail
MACHINE=${1:-c3-standard-4}; shift || true
ZONES=("$@"); [ ${#ZONES[@]} -gt 0 ] || ZONES=(us-central1-a)
export CLOUDSDK_CORE_PROJECT=${GCP_PROJECT:-opnca-512119}
export CLOUDSDK_CORE_ACCOUNT=${GCP_ACCOUNT:-j.prybylski@gmail.com}
export CLOUDSDK_CORE_DISABLE_PROMPTS=1
W=${OPNCA_R:-/Users/jprybylski/opnca/bindings/r}
RUSTC_VERSION=$(rustc --version | awk '{print $2}')
VM=opnca-schedloop-$(date +%H%M%S)
OUT=OUTPUTS

[ "$(basename "$PWD")" = publication ] || { echo "run from publication/" >&2; exit 1; }
[ -z "$(git -C "$W" status --porcelain)" ] || { echo "$W is not clean" >&2; exit 1; }
PKG_COMMIT=$(git -C "$W" rev-parse HEAD)
STAGE=$(mktemp -d)
ZONE=
trap '[ "${KEEP_VM:-0}" = 1 ] || { [ -z "$ZONE" ] || gcloud compute instances delete "$VM" --zone="$ZONE" --quiet >/dev/null 2>&1 || true; }; rm -rf "$STAGE"' EXIT

git -C "$W" archive --prefix=opnca-r/ HEAD | gzip > "$STAGE/opnca-r.tar.gz"
cp scripts/sampling_schedules.R scripts/pknca_loop_timing.R "$STAGE/"

for z in "${ZONES[@]}"; do
  echo "creating $VM ($MACHINE, $z)"
  if gcloud compute instances create "$VM" --zone="$z" --machine-type="$MACHINE" \
       --image-family=debian-12 --image-project=debian-cloud \
       --boot-disk-size=30GB --boot-disk-type=pd-balanced \
       --max-run-duration=60m --instance-termination-action=DELETE --quiet; then
    ZONE=$z; break
  fi
done
[ -n "$ZONE" ] || { echo "no zone had capacity" >&2; exit 1; }

cat > "$STAGE/remote.sh" <<EOF
set -euo pipefail
exec > ~/run.log 2>&1
sudo apt-get update -qq && sudo apt-get install -y -qq build-essential curl pkg-config xz-utils r-base-dev r-cran-r6 >/dev/null
curl -sSf https://sh.rustup.rs | sh -s -- -y --profile minimal --default-toolchain $RUSTC_VERSION >/dev/null
. ~/.cargo/env
mkdir -p ~/Rlib ~/out && tar -xzf ~/opnca-r.tar.gz -C ~
export NOT_CRAN=true CARGO_BUILD_JOBS=4 MAKEFLAGS=-j4
start=\$(date +%s)
R CMD INSTALL --no-docs --no-test-load --library=\$HOME/Rlib ~/opnca-r
echo "package build seconds: \$((\$(date +%s) - start))"
sudo apt-get install -y -qq r-cran-dplyr r-cran-tidyr r-cran-checkmate r-cran-digest r-cran-rlang r-cran-stringr r-cran-purrr r-cran-tibble >/dev/null || true
Rscript -e 'install.packages(c("PKNCA", "NonCompart"), lib = file.path(Sys.getenv("HOME"), "Rlib"), repos = "https://cloud.r-project.org", Ncpus = 4)' || echo "PKNCA/NonCompart install failed"

export R_LIBS=\$HOME/Rlib
{
  echo "machine_type: $MACHINE"; echo "zone: $ZONE"; echo "date: \$(date -u +%FT%TZ)"
  echo "rustc: \$(rustc --version)"; echo "R: \$(R --version | head -1)"
  echo "opnca-r commit: $PKG_COMMIT"
  echo "opnca: \$(Rscript -e 'cat(as.character(packageVersion("opnca")))')"
  uname -a; lscpu; echo; head -3 /etc/os-release
} > ~/out/machine.txt
timeout 40m Rscript ~/sampling_schedules.R --out ~/out
echo "R work seconds so far: \$((\$(date +%s) - start))"
timeout 30m Rscript ~/pknca_loop_timing.R --out ~/out || echo "loop timing did not finish"
echo "total seconds: \$((\$(date +%s) - start))"
touch ~/DONE
EOF

for i in $(seq 1 30); do
  gcloud compute ssh "$VM" --zone="$ZONE" --quiet --command=true >/dev/null 2>&1 && break
  sleep 10
done
gcloud compute scp --zone="$ZONE" --quiet "$STAGE"/opnca-r.tar.gz "$STAGE"/sampling_schedules.R "$STAGE"/pknca_loop_timing.R "$STAGE"/remote.sh "$VM":~/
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
gcloud compute scp --zone="$ZONE" --quiet --recurse "$VM":~/out/* "$STAGE/back"/ || true
gcloud compute scp --zone="$ZONE" --quiet "$VM":~/run.log "$STAGE/back"/ || true
if [ "$done_flag" = 1 ] && [ -e "$STAGE/back/tables/sampling-schedules-data.csv" ]; then
  mkdir -p "$OUT/tables" "$OUT/validation/raw-schedule"
  cp "$STAGE/back/tables/sampling-schedules-data.csv" "$OUT/tables/"
  cp "$STAGE/back/validation/raw-schedule/"* "$OUT/validation/raw-schedule/"
  cp "$STAGE/back/machine.txt" "$STAGE/back/run.log" "$OUT/validation/raw-schedule/"
  echo "output in $OUT/tables and $OUT/validation/raw-schedule"
else
  mkdir -p "$OUT/validation/raw-schedule-failed"; cp -R "$STAGE/back/." "$OUT/validation/raw-schedule-failed/" || true
  echo "the run did not finish; log copied to $OUT/validation/raw-schedule-failed" >&2
fi

# tear down now, then check that nothing billable is left
gcloud compute instances delete "$VM" --zone="$ZONE" --quiet >/dev/null 2>&1 || true
ZONE=
left=$( { gcloud compute instances list --format='value(name)'; gcloud compute disks list --format='value(name)'; gcloud compute addresses list --format='value(name)'; } 2>&1 )
if [ -n "$left" ]; then echo "RESOURCES LEFT IN THE PROJECT:" >&2; echo "$left" >&2; exit 1; fi
echo "no instances, disks or addresses left"
[ "$done_flag" = 1 ]
