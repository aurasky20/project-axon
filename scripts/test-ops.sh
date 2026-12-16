#!/usr/bin/env bash
# Uji fitur ubah status pesanan (halaman Operasional): hak akses role, validasi API, siklus
# On Hold -> Approved/Rejected -> On Hold, dan catatan audit. Perubahan data dikembalikan di akhir uji,
# namun baris audit tetap tersimpan (memang tujuannya).
source "$(dirname "$0")/lib.sh"
OPS="${OPS_DB_USER:-axon_ops}"
APP="${APP_DB_USER:-axon_app}"
ops_psql() { psql_as "$OPS" ops_db_password.txt "$@"; }
BODY="$(mktemp)"; trap 'rm -f "$BODY"' EXIT

api_post() { # api_post <nomor-pesanan> <status> [catatan] -> cetak kode HTTP, isi respons di $BODY
  local note="${3:-}"
  curl -ks -m 10 -o "$BODY" -w '%{http_code}' -X POST \
    -H 'Content-Type: application/json' -H 'X-Requested-With: axon-dashboard' \
    -d "{\"status\":\"$2\",\"note\":\"$note\"}" "$BASE_HTTPS/api/orders/$1/status"
}
expect() { # expect <deskripsi> <kode-diharapkan> <kode-aktual>
  if [[ "$2" == "$3" ]]; then pass "$1 (HTTP $3)"; else fail "$1 (HTTP $3, diharapkan $2): $(cat "$BODY")"; fi
}

echo "== Fitur ubah status pesanan =="
echo "-- Hak akses role"
FN="public.change_order_status(integer,text,text,text)"
[[ "$(scalar "SELECT has_function_privilege('$OPS','$FN','EXECUTE')")" == "t" ]] && pass "$OPS boleh EXECUTE change_order_status" || fail "$OPS tidak boleh EXECUTE fungsi"
[[ "$(scalar "SELECT has_function_privilege('$APP','$FN','EXECUTE')")" == "f" ]] && pass "$APP (baca-saja) tidak boleh EXECUTE fungsi" || fail "$APP seharusnya tidak boleh EXECUTE fungsi"
check_not "$OPS ditolak membaca tabel customers"       ops_psql -c "SELECT * FROM customers LIMIT 1"
check_not "$OPS ditolak UPDATE langsung ke orders"     ops_psql -c "UPDATE orders SET status = 'Shipped' WHERE order_number = 0"
check_not "$OPS ditolak membaca tabel audit langsung"  ops_psql -c "SELECT * FROM ops.order_status_log"
check_not "$APP ditolak membaca tabel audit"           psql_as "$APP" app_db_password.txt -c "SELECT * FROM ops.order_status_log"
check     "$APP dapat membaca view riwayat"            psql_as "$APP" app_db_password.txt -c "SELECT * FROM v_order_status_log"

echo "-- Validasi API"
SHIPPED="$(scalar "SELECT order_number FROM orders WHERE status = 'Shipped' ORDER BY 1 LIMIT 1")"
expect "Status tidak valid ditolak"                    400 "$(api_post 10100 Shipped)"
expect "Pesanan tidak ada"                             404 "$(api_post 99999999 Approved)"
expect "Pesanan Shipped tidak boleh disetujui"         409 "$(api_post "$SHIPPED" Approved)"

echo "-- Siklus keputusan"
ORDER="$(scalar "SELECT order_number FROM orders WHERE status = 'On Hold' ORDER BY 1 LIMIT 1")"
if [[ -z "$ORDER" ]]; then
  info "Tidak ada pesanan On Hold; siklus keputusan dilewati."
else
  hold_before="$(scalar "SELECT on_hold_orders FROM v_summary")"
  audit_before="$(scalar "SELECT count(*) FROM ops.order_status_log WHERE order_number = $ORDER")"

  expect "Setujui pesanan #$ORDER"                     200 "$(api_post "$ORDER" Approved 'Uji otomatis: setujui')"
  [[ "$(scalar "SELECT status FROM orders WHERE order_number = $ORDER")" == "Approved" ]] && pass "Status di database menjadi Approved" || fail "Status database bukan Approved"
  [[ "$(scalar "SELECT on_hold_orders FROM v_summary")" == "$((hold_before - 1))" ]] && pass "KPI On Hold berkurang satu" || fail "KPI On Hold tidak berubah"
  expect "Persetujuan kedua ditolak (sudah bukan On Hold)" 409 "$(api_post "$ORDER" Approved)"

  expect "Kembalikan ke On Hold"                       200 "$(api_post "$ORDER" 'On Hold' 'Uji otomatis: kembalikan')"
  expect "Tolak pesanan #$ORDER"                       200 "$(api_post "$ORDER" Rejected 'Uji otomatis: tolak')"
  [[ "$(scalar "SELECT status FROM orders WHERE order_number = $ORDER")" == "Rejected" ]] && pass "Status di database menjadi Rejected" || fail "Status database bukan Rejected"
  expect "Kembalikan lagi ke On Hold"                  200 "$(api_post "$ORDER" 'On Hold')"

  [[ "$(scalar "SELECT status FROM orders WHERE order_number = $ORDER")" == "On Hold" ]] && pass "Data dipulihkan: pesanan #$ORDER kembali On Hold" || fail "Pesanan #$ORDER tidak kembali On Hold"
  audit_after="$(scalar "SELECT count(*) FROM ops.order_status_log WHERE order_number = $ORDER")"
  [[ "$((audit_after - audit_before))" == 4 ]] && pass "Audit mencatat 4 perubahan (request_id tersimpan)" || fail "Jumlah baris audit tidak sesuai ($audit_before -> $audit_after)"
  [[ "$(scalar "SELECT count(*) FROM ops.order_status_log WHERE order_number = $ORDER AND request_id IS NULL")" == 0 ]] && pass "Setiap baris audit memiliki request_id" || fail "Ada baris audit tanpa request_id"
fi
summary
