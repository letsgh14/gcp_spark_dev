#!/usr/bin/env bash
# Tworzy snapshoty wszystkich dysków klastra Spark (strefa odczytywana z dysku).
# Użycie: ./scripts/snapshot_disks.sh
set -euo pipefail

PROJECT="letscodeai-kursant3"
REGION="europe-central2"
CLUSTER="spark-training-cluster"
TS="$(date -u +%Y%m%d-%H%M%S)"

# Przerywa, jeśli na klastrze trwają zadania Dataproc
# (nie wykrywa spark-submit uruchomionego przez SSH).
sprawdz_zadania() {
  local aktywne
  aktywne="$(gcloud dataproc jobs list --project="$PROJECT" --region="$REGION" \
    --cluster="$CLUSTER" --state-filter=active --format='value(reference.jobId)')"
  if [[ -n "$aktywne" ]]; then
    echo "Przerywam, trwają zadania: $aktywne" >&2
    exit 1
  fi
}

DYSKI="$(gcloud compute disks list --project="$PROJECT" \
  --filter="labels.goog-dataproc-cluster-name=$CLUSTER" \
  --sort-by=name --format='csv[no-heading](name,zone.basename())')"
[[ -n "$DYSKI" ]] || { echo "Nie znaleziono dysków klastra" >&2; exit 1; }

for wpis in $DYSKI; do
  dysk="${wpis%%,*}"
  strefa="${wpis##*,}"
  sprawdz_zadania
  echo "Snapshot: $dysk ($strefa)"
  gcloud compute snapshots create "${dysk}-${TS}" \
    --project="$PROJECT" \
    --source-disk="$dysk" \
    --source-disk-zone="$strefa" \
    --storage-location="$REGION"
done
