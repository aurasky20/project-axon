#!/usr/bin/env bash
# Pustaka kecil untuk skrip uji: hasil PASS/FAIL, ringkasan, dan helper psql/curl.
# Dipakai dengan:  source "$(dirname "$0")/lib.sh"

cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1

if [[ ! -f .env ]]; then
  echo "[FAIL] File .env tidak ditemukan. Jalankan ./scripts/setup.sh dahulu." >&2
  exit 1
fi
set -a; source .env; set +a

export BASE_HTTPS="https://localhost:${HTTPS_PORT:-8443}"
export BASE_HTTP="http://localhost:${HTTP_PORT:-8080}"
PASS_COUNT=0
FAIL_COUNT=0

pass() { echo "[PASS] $*"; PASS_COUNT=$((PASS_COUNT + 1)); }
fail() { echo "[FAIL] $*" >&2; FAIL_COUNT=$((FAIL_COUNT + 1)); }
info() { echo "[INFO] $*"; }

# check "deskripsi" perintah...   -> PASS bila perintah sukses (kode 0)
check() {
  local desc="$1"; shift
  if "$@" >/dev/null 2>&1; then pass "$desc"; else fail "$desc"; fi
}
# check_not "deskripsi" perintah... -> PASS bila perintah GAGAL (kontrol akses/penolakan)
check_not() {
  local desc="$1"; shift
  if "$@" >/dev/null 2>&1; then fail "$desc"; else pass "$desc"; fi
}

summary() {
  echo "-----------------------------------------"
  echo "Ringkasan: ${PASS_COUNT} PASS, ${FAIL_COUNT} FAIL"
  [[ "$FAIL_COUNT" -eq 0 ]]
}

# psql sebagai admin (socket lokal di dalam container)
psql_admin() {
  docker compose exec -T db psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" "$@"
}
# psql sebagai role tertentu lewat TCP (password diverifikasi): psql_as <user> <file-secret> args...
psql_as() {
  local user="$1" secret="$2"; shift 2
  docker compose exec -T -e PGPASSWORD="$(cat "secrets/${secret}")" db \
    psql -v ON_ERROR_STOP=1 -h 127.0.0.1 --username "$user" --dbname "$POSTGRES_DB" "$@"
}
# Nilai skalar dari query admin
scalar() { psql_admin --tuples-only --no-align --command "$1" | tr -d '[:space:]'; }

wait_healthy() { # wait_healthy <container> [detik]
  local name="$1" max="${2:-90}" i status
  for ((i = 0; i < max; i += 2)); do
    status="$(docker inspect -f '{{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}}' "$name" 2>/dev/null || true)"
    [[ "$status" == "healthy" ]] && return 0
    sleep 2
  done
  return 1
}
