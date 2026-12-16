#!/usr/bin/env bash
# Backup logis PostgreSQL (format custom) + checksum SHA-256. Waktu dalam UTC.
set -Eeuo pipefail
cd "$(dirname "$0")/.."
[[ -f .env ]] || { echo "[FAIL] File .env tidak ditemukan." >&2; exit 1; }
set -a; source .env; set +a

mkdir -p backup
STAMP="$(date -u +%Y%m%dT%H%M%SZ)"
DUMP="backup/${POSTGRES_DB}-${STAMP}.dump"

docker compose exec -T db pg_dump --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" \
  --format custom --no-owner --no-privileges > "$DUMP"

test -s "$DUMP" || { echo "[FAIL] Dump kosong: $DUMP" >&2; rm -f "$DUMP"; exit 1; }
( cd backup && sha256sum "$(basename "$DUMP")" > "$(basename "$DUMP").sha256" )

echo "[PASS] Backup   : $DUMP ($(du -h "$DUMP" | cut -f1))"
echo "[PASS] Checksum : ${DUMP}.sha256"
