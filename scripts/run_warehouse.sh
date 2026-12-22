#!/usr/bin/env bash
# Full refresh: staging, cleaning, dimensi, fact, lalu validasi.
set -euo pipefail
cd "$(dirname "$0")/.."

bash scripts/load_staging.sh

# Satu transaksi untuk pembangunan ulang warehouse. Gagal satu langkah,
# rollback seluruh perubahan warehouse (staging sudah dimuat sebelumnya).
docker compose exec -T db psql -U postgres -v ON_ERROR_STOP=1 -1 \
  -f /sql/01_clean.sql \
  -f /sql/02_dim.sql \
  -f /sql/03_fact.sql \
  -f /sql/04_validation.sql
