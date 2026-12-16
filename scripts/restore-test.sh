#!/usr/bin/env bash
# Uji restore ke database TERPISAH (tidak menyentuh database yang sedang dipakai),
# membandingkan jumlah baris dengan database sumber, dan mengukur waktu pemulihan (bukti RTO).
# Pemakaian: scripts/restore-test.sh backup/axon-YYYYMMDDTHHMMSSZ.dump [--keep]
set -Eeuo pipefail
cd "$(dirname "$0")/.."
[[ -f .env ]] || { echo "[FAIL] File .env tidak ditemukan." >&2; exit 1; }
set -a; source .env; set +a

DUMP="${1:-}"
KEEP="${2:-}"
TEST_DB="${POSTGRES_DB}_restore_test"
[[ -n "$DUMP" && -s "$DUMP" ]] || { echo "Penggunaan: $0 backup/nama-file.dump [--keep]" >&2; exit 1; }

if [[ -f "${DUMP}.sha256" ]]; then
  ( cd "$(dirname "$DUMP")" && sha256sum --check "$(basename "$DUMP").sha256" )
else
  echo "[WARN] Checksum tidak ditemukan; integritas file tidak diverifikasi." >&2
fi

dexec() { docker compose exec -T db "$@"; }
count() { # count <database> <tabel>
  dexec psql --username "$POSTGRES_USER" --dbname "$1" --tuples-only --no-align --command "SELECT count(*) FROM $2;" | tr -d '[:space:]'
}

START=$SECONDS
dexec dropdb   --username "$POSTGRES_USER" --if-exists "$TEST_DB"
dexec createdb --username "$POSTGRES_USER" "$TEST_DB"
dexec pg_restore --username "$POSTGRES_USER" --dbname "$TEST_DB" --no-owner --no-privileges < "$DUMP"
ELAPSED=$((SECONDS - START))

STATUS=0
for table in customers orders order_details payments products; do
  src="$(count "$POSTGRES_DB" "$table")"; dst="$(count "$TEST_DB" "$table")"
  if [[ "$src" == "$dst" ]]; then echo "[PASS] $table: sumber=$src restore=$dst"
  else echo "[FAIL] $table: sumber=$src restore=$dst" >&2; STATUS=1; fi
done
echo "[INFO] Waktu restore (bukti RTO lab): ${ELAPSED} detik"

if [[ "$KEEP" != "--keep" ]]; then dexec dropdb --username "$POSTGRES_USER" "$TEST_DB"; fi
[[ "$STATUS" -eq 0 ]] && echo "[PASS] Restore berhasil diverifikasi." || { echo "[FAIL] Restore tidak sesuai sumber." >&2; exit 1; }
