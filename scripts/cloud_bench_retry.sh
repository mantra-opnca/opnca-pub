#!/usr/bin/env bash
# Retries scripts/cloud_bench.sh across zones until Compute Engine grants capacity (stockouts are common for the newest families).
# Usage: [RUSTFLAGS_EXTRA=...] scripts/cloud_bench_retry.sh <tag> <machine-type> <x86|arm> [rounds; default 20]
# Only a failed VM creation moves on to the next zone; a failure after the VM exists is reported and stops (the VM is deleted by cloud_bench.sh).
set -uo pipefail
TAG=$1; MACHINE=$2; ARCH=$3; ROUNDS=${4:-20}
ZONES=(us-central1-a us-central1-b us-central1-c us-central1-f us-east1-b us-east1-c us-east1-d us-east4-a us-east4-b us-east4-c us-west1-a us-west1-b us-west1-c us-west4-a us-west4-b us-west4-c)
for r in $(seq 1 "$ROUNDS"); do
  for z in "${ZONES[@]}"; do
    LOG=/private/tmp/claude-501/$TAG.log
    if scripts/cloud_bench.sh "$TAG" "$MACHINE" "$z" "$ARCH" > "$LOG" 2>&1; then echo "$TAG done in $z"; exit 0; fi
    if grep -qE "stockout|ZONE_RESOURCE_POOL_EXHAUSTED|does not exist in zone|not found|QUOTA" "$LOG" && ! grep -q "^running; polling" "$LOG"; then continue; fi
    echo "$TAG failed in $z (not a capacity error); see $LOG"; exit 1
  done
  sleep 120
done
echo "$TAG: no capacity after $ROUNDS rounds"; exit 2
