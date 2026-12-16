#!/usr/bin/env bash
# Bab 4: uji penerimaan web service (Nginx reverse proxy, TLS, header, log, isolasi).
# Pemakaian: scripts/test-web.sh [--with-failure]   (--with-failure: matikan backend 5 detik, uji respons 503)
source "$(dirname "$0")/lib.sh"
PORT="${HTTPS_PORT:-8443}"

code()    { curl -ks -m 10 -o /dev/null -w '%{http_code}' "$@"; }
headers() { curl -ks -m 10 -D - -o /dev/null "$1" | tr -d '\r'; }
has_header() { headers "$BASE_HTTPS/" | grep -qi "^$1:"; }
tls_info()   { echo | timeout 10 openssl s_client -connect "localhost:${PORT}" -servername localhost 2>&1; }
running()    { docker compose ps --status running --services | grep -qx "$1"; }
no_published() { ! docker compose ps --format '{{.Service}}|{{.Ports}}' | grep -E '^(db|backend)\|.*->'; }
expect_code() { # expect_code <deskripsi> <kode-yang-diterima-regex> curl-args...
  local desc="$1" re="$2"; shift 2
  local got; got="$(code "$@")"
  if [[ "$got" =~ $re ]]; then pass "$desc (HTTP $got)"; else fail "$desc (HTTP $got, diharapkan $re)"; fi
}

echo "== Bab 4: Web service, reverse proxy, TLS =="
check "Konfigurasi Compose valid"                  docker compose config --quiet
check "Container proxy berjalan"                   running proxy
check "Container backend berjalan"                 running backend
check "Sintaks Nginx valid (nginx -t)"             docker compose exec -T proxy nginx -t

expect_code "HTTP diarahkan ke HTTPS"              '^301$' "$BASE_HTTP/"
expect_code "HTTPS menyajikan dashboard"           '^200$' "$BASE_HTTPS/"
expect_code "File statis Chart.js lokal tersedia"  '^200$' "$BASE_HTTPS/vendor/chart.umd.js"
expect_code "API melalui proxy (/api/health)"      '^200$' "$BASE_HTTPS/api/health"
expect_code "Route tidak dikenal -> 404"           '^404$' "$BASE_HTTPS/tidak-ada"
expect_code "Metode POST ke API ditolak"           '^(403|405)$' -X POST "$BASE_HTTPS/api/summary"

check "TLS 1.2/1.3 berhasil dinegosiasikan"        bash -c "echo | timeout 10 openssl s_client -connect localhost:${PORT} -servername localhost 2>&1 | grep -Eq 'TLSv1\.[23]'"
check "Sertifikat dipercaya bila CA lab dipakai (SAN localhost)" curl -s -m 10 --cacert certs/lab.crt -o /dev/null "$BASE_HTTPS/api/health"
check_not "Hostname tidak cocok ditolak"           curl -s -m 10 --cacert certs/lab.crt --resolve "wrong.example:${PORT}:127.0.0.1" -o /dev/null "https://wrong.example:${PORT}/"
check "Sertifikat belum kedaluwarsa (24 jam ke depan)" openssl x509 -checkend 86400 -noout -in certs/lab.crt
info "$(openssl x509 -in certs/lab.crt -noout -subject -enddate | tr '\n' ' ')"

for h in strict-transport-security x-content-type-options x-frame-options content-security-policy referrer-policy x-request-id; do
  check "Header respons: $h" has_header "$h"
done

check "Hanya proxy yang memiliki published port (db dan backend tidak)" no_published
check_not "Backend tidak dapat diakses langsung dari host (port 3000)" curl -s -m 3 "http://localhost:3000/api/health"
check "Proxy dapat menjangkau backend lewat nama service" docker compose exec -T proxy wget -qO- http://backend:3000/api/health
check_not "Proxy TIDAK dapat menjangkau db (beda network)" docker compose exec -T proxy getent hosts db

echo "-- Route tulis (ubah status pesanan) tanpa mengubah data"
expect_code "GET ke route tulis ditolak Nginx"                 '^403$' "$BASE_HTTPS/api/orders/10100/status"
expect_code "POST tanpa header X-Requested-With ditolak"       '^403$' -X POST -H 'Content-Type: application/json' -d '{"status":"Approved"}' "$BASE_HTTPS/api/orders/10100/status"
expect_code "POST dengan Origin lintas-situs ditolak"          '^403$' -X POST -H 'Content-Type: application/json' -H 'X-Requested-With: axon-dashboard' -H 'Origin: https://evil.example' -d '{"status":"Approved"}' "$BASE_HTTPS/api/orders/10100/status"
expect_code "Status tujuan tidak valid -> 400"                 '^400$' -X POST -H 'Content-Type: application/json' -H 'X-Requested-With: axon-dashboard' -d '{"status":"Shipped"}' "$BASE_HTTPS/api/orders/10100/status"
expect_code "Pesanan tidak ada -> 404"                         '^404$' -X POST -H 'Content-Type: application/json' -H 'X-Requested-With: axon-dashboard' -d '{"status":"Approved"}' "$BASE_HTTPS/api/orders/99999999/status"
expect_code "Pesanan Shipped tidak boleh disetujui -> 409"     '^409$' -X POST -H 'Content-Type: application/json' -H 'X-Requested-With: axon-dashboard' -d '{"status":"Approved"}' "$BASE_HTTPS/api/orders/10100/status"

curl -ks -m 10 -o /dev/null "$BASE_HTTPS/api/summary"   # pastikan ada entri log terbaru
check "Access log JSON dengan request_id tersimpan di host" bash -c 'tail -n 20 logs/nginx/access.log | grep -q "\"request_id\""'
info "Port terbuka: $(docker compose port proxy 443 2>/dev/null | tr '\n' ' ')"

if [[ "${1:-}" == "--with-failure" ]]; then
  info "Skenario kegagalan: backend dihentikan sementara"
  docker compose stop backend >/dev/null
  expect_code "Backend mati -> proxy membalas 503 terkendali" '^503$' "$BASE_HTTPS/api/summary"
  docker compose start backend >/dev/null
  if wait_healthy axon-api 60; then pass "Backend pulih dan healthy"; else fail "Backend tidak pulih dalam 60 detik"; fi
fi

summary
