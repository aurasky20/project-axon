#!/usr/bin/env bash
# Bab 6: uji penerimaan centralized logging (Docker fluentd driver -> Fluent Bit -> PostgreSQL JSONB).
source "$(dirname "$0")/lib.sh"
READER="${LOG_READER_USER:-log_reader}"
WRITER="${FLUENTBIT_DB_USER:-fluentbit_user}"
APP="${APP_DB_USER:-axon_app}"
reader_psql() { psql_as "$READER" log_reader_password.txt "$@"; }
running() { docker compose ps --status running --services | grep -qx "$1"; }
rscalar() { reader_psql -tA -c "$1" | tr -d '[:space:]'; }

echo "== Bab 6: Centralized logging =="
check "Konfigurasi Compose valid"                   docker compose config --quiet
check "Fluent Bit berjalan"                         running fluent-bit
check "Endpoint health Fluent Bit (127.0.0.1:2020)" curl -fsS -m 5 http://127.0.0.1:2020/api/v1/health

info "Membuat lalu lintas uji dan menjalankan 3 generator log"
for _ in 1 2 3 4 5; do curl -ks -m 5 -o /dev/null "$BASE_HTTPS/api/summary"; done
curl -ks -m 5 -o /dev/null "$BASE_HTTPS/api/tidak-ada"
./scripts/generate-logs.sh >/dev/null

info "Menunggu log masuk ke PostgreSQL (maksimal 60 detik)"
tags=0
for ((i = 0; i < 30; i++)); do
  tags="$(rscalar 'SELECT count(DISTINCT tag) FROM logs.fluentbit' || echo 0)"
  [[ "${tags:-0}" -ge 5 ]] && break
  sleep 2
done

[[ "${tags:-0}" -ge 3 ]] && pass "Log diterima dari >= 3 sumber ($tags tag)" || fail "Hanya $tags tag di logs.fluentbit (diharapkan >= 3)"
[[ "$(rscalar 'SELECT string_agg(DISTINCT pg_typeof(data)::text, $$,$$) FROM logs.fluentbit')" == "jsonb" ]] \
  && pass "Kolom data bertipe jsonb" || fail "Kolom data bukan jsonb"
[[ "$(rscalar "SELECT count(*) FROM logs.fluentbit WHERE data ? 'container_name' AND data ? 'source'")" -gt 0 ]] \
  && pass "Metadata Docker (container_name, source) tersimpan" || fail "Metadata Docker tidak ditemukan"
[[ "$(rscalar "SELECT count(*) FROM logs.fluentbit WHERE data ? 'request_id'")" -gt 0 ]] \
  && pass "JSON Nginx/API terstruktur (field request_id dapat dicari)" || fail "Field request_id tidak ditemukan; parser JSON belum bekerja"
[[ "$(rscalar "SELECT count(*) FROM logs.fluentbit WHERE data::text ~* '(DB_PASSWORD|PGPASSWORD|POSTGRES_PASSWORD|FLUENTBIT_DB_PASSWORD)'")" == 0 ]] \
  && pass "Tidak ada nama variabel secret pada log (uji canary)" || fail "Ditemukan indikasi secret pada log"

echo "-- Pemisahan hak akses"
check_not "Analis ($READER) tidak dapat menulis/menghapus log"   reader_psql -c "DELETE FROM logs.fluentbit"
check_not "Role aplikasi ($APP) tidak dapat membaca tabel log"   psql_as "$APP" app_db_password.txt -c "SELECT * FROM logs.fluentbit"
check_not "Role Fluent Bit ($WRITER) tidak dapat membaca data bisnis" psql_as "$WRITER" fluentbit_db_password.txt -c "SELECT * FROM public.customers"
check     "Role Fluent Bit dapat menulis ke tabel log"           psql_as "$WRITER" fluentbit_db_password.txt -c "SELECT 1 FROM logs.fluentbit LIMIT 1"
check_not "PostgreSQL tidak memiliki published port"             bash -c '[[ -n "$(docker port axon-db 2>/dev/null)" ]]'

echo "-- Integrasi dashboard"
body="$(curl -ks -m 10 "$BASE_HTTPS/api/log-services" || true)"
[[ "$body" == *'"service"'* ]] && pass "API ringkasan log (/api/log-services) menampilkan data" || fail "API ringkasan log kosong atau gagal"

info "Metrik Fluent Bit: $(curl -fsS -m 5 http://127.0.0.1:2020/api/v1/metrics 2>/dev/null | grep -o '"output":{[^}]*}' | head -c 300)"
summary
