#!/usr/bin/env bash
# Menjalankan 3 container generator (auth, api, worker) yang menulis log INFO/WARN/ERROR ke Fluent Bit.
set -Eeuo pipefail
cd "$(dirname "$0")/.."
[[ -f .env ]] || { echo "[FAIL] File .env tidak ditemukan." >&2; exit 1; }

docker compose up -d db fluent-bit
for attempt in {1..30}; do
  if curl -fsS http://127.0.0.1:2020/api/v1/health >/dev/null 2>&1; then break; fi
  [[ "$attempt" -eq 30 ]] && { echo "[FAIL] Endpoint kesehatan Fluent Bit belum siap." >&2; exit 1; }
  sleep 2
done

docker compose --profile logtest up -d --force-recreate generator-auth generator-api generator-worker
echo "[PASS] Tiga generator dijalankan. Tunggu sekitar 25 detik, lalu: ./scripts/query-logs.sh"
