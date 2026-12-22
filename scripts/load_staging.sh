#!/usr/bin/env bash
# Tugas 2 (sudah disiapkan): memuat kedua CSV ke tabel staging.
# Aman dijalankan berulang kali: tabel staging dibuat ulang setiap kali.
# Jalankan dari folder repository:  ./scripts/load_staging.sh
set -euo pipefail
cd "$(dirname "$0")/.."

PSQL="docker compose exec -T db psql -U postgres -v ON_ERROR_STOP=1 -q"

echo "0/3 Menunggu PostgreSQL siap..."
for i in $(seq 1 60); do
  docker compose exec -T db pg_isready -h 127.0.0.1 -U postgres >/dev/null 2>&1 && break
  if [ "$i" -eq 60 ]; then
    echo "PostgreSQL belum siap. Sudah menjalankan 'docker compose up -d'? Cek dengan 'docker compose ps'."
    exit 1
  fi
  sleep 1
done

echo "1/3 Membuat tabel staging..."
$PSQL -f /sql/00_staging.sql

echo "2/3 Memuat CSV..."
$PSQL -c "\copy stg_service_requests FROM '/data/service_requests_raw.csv' CSV HEADER"
$PSQL -c "\copy stg_unit_mapping FROM '/data/unit_mapping.csv' CSV HEADER"

echo "3/3 Jumlah baris:"
$PSQL -c "SELECT 'stg_service_requests' AS tabel, COUNT(*) AS baris FROM stg_service_requests
          UNION ALL
          SELECT 'stg_unit_mapping', COUNT(*) FROM stg_unit_mapping;"
