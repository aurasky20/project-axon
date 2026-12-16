#!/usr/bin/env bash
# Retensi log: hapus event lebih lama dari N hari (default 7) secara bertahap agar tabel tidak terkunci lama.
# Pemakaian: scripts/log-retention.sh [hari]      Contoh cron (tiap hari 02:15):
#   15 2 * * * cd /path/axon-dashboard && ./scripts/log-retention.sh 7 >> logs/retention.log 2>&1
set -Eeuo pipefail
cd "$(dirname "$0")/.."
[[ -f .env ]] || { echo "[FAIL] File .env tidak ditemukan." >&2; exit 1; }
set -a; source .env; set +a

DAYS="${1:-${LOG_RETENTION_DAYS:-7}}"
[[ "$DAYS" =~ ^[0-9]+$ ]] || { echo "[FAIL] Jumlah hari harus bilangan bulat." >&2; exit 1; }
BATCH=5000
TOTAL=0

while :; do
  deleted="$(docker compose exec -T db psql --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" --tuples-only --no-align --command \
    "WITH old AS (SELECT ctid FROM logs.fluentbit WHERE time < now() - make_interval(days => ${DAYS}) LIMIT ${BATCH}), d AS (DELETE FROM logs.fluentbit WHERE ctid IN (SELECT ctid FROM old) RETURNING 1) SELECT count(*) FROM d;" | tr -d '[:space:]')"
  TOTAL=$((TOTAL + deleted))
  [[ "$deleted" -lt "$BATCH" ]] && break
done

docker compose exec -T db psql --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" --command "VACUUM (ANALYZE) logs.fluentbit;" >/dev/null
echo "[PASS] $(date -u +%FT%TZ) retensi ${DAYS} hari: ${TOTAL} event dihapus."
