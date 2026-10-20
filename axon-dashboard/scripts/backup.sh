#!/usr/bin/env bash
# Backup logis PostgreSQL (format custom) + checksum.
set -euo pipefail
cd "$(dirname "$0")/.."
set -a; source .env; set +a
STAMP=$(date +%Y%m%d-%H%M%S)
FILE="axon-${STAMP}.dump"
docker compose exec -T db pg_dump -U "$POSTGRES_USER" -d "$POSTGRES_DB" -Fc > "backup/${FILE}"
(cd backup && sha256sum "$FILE" | tee "${FILE}.sha256")
echo "Backup tersimpan: backup/${FILE}"
