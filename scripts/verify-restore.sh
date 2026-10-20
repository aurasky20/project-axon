#!/usr/bin/env bash
# Uji restore ke database terpisah (bukan ke database yang sedang dipakai).
# Pemakaian: scripts/verify-restore.sh backup/axon-YYYYMMDD-HHMMSS.dump
set -euo pipefail
cd "$(dirname "$0")/.."
set -a; source .env; set +a
FILE="${1:?Beri path file dump}"
TEST_DB="${POSTGRES_DB}_restore_test"

psql_db() { docker compose exec -T db psql -U "$POSTGRES_USER" -v ON_ERROR_STOP=1 "$@"; }

psql_db -d postgres -c "DROP DATABASE IF EXISTS ${TEST_DB}" -c "CREATE DATABASE ${TEST_DB}"
docker compose exec -T db pg_restore -U "$POSTGRES_USER" -d "$TEST_DB" --no-owner < "$FILE"
echo "--- jumlah baris (hasil restore) ---"
psql_db -d "$TEST_DB" -tA -c "SELECT 'customers', COUNT(*) FROM customers UNION ALL SELECT 'orders', COUNT(*) FROM orders UNION ALL SELECT 'order_details', COUNT(*) FROM order_details"
echo "--- jumlah baris (database asli) ---"
psql_db -d "$POSTGRES_DB" -tA -c "SELECT 'customers', COUNT(*) FROM customers UNION ALL SELECT 'orders', COUNT(*) FROM orders UNION ALL SELECT 'order_details', COUNT(*) FROM order_details"
psql_db -d postgres -c "DROP DATABASE ${TEST_DB}"
echo "Restore berhasil diverifikasi."
