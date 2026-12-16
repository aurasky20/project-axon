#!/usr/bin/env bash
# Menjalankan queries/analysis.sql sebagai role analis (log_reader, read-only).
set -Eeuo pipefail
cd "$(dirname "$0")/.."
[[ -f .env ]] || { echo "[FAIL] File .env tidak ditemukan." >&2; exit 1; }
set -a; source .env; set +a

docker compose exec -T -e PGPASSWORD="$(cat secrets/log_reader_password.txt)" db \
  psql -h 127.0.0.1 --username "${LOG_READER_USER:-log_reader}" --dbname "$POSTGRES_DB" \
  --file /dev/stdin < queries/analysis.sql
