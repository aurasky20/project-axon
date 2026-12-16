#!/usr/bin/env bash
# Bab 5: uji penerimaan PostgreSQL (volume, init, healthcheck, least privilege, constraint, backup-restore).
# Pemakaian: scripts/test-db.sh [--with-restart]   (--with-restart: restart db, bukti persistensi data)
source "$(dirname "$0")/lib.sh"
APP="${APP_DB_USER:-axon_app}"
app_psql() { psql_as "$APP" app_db_password.txt "$@"; }
no_db_port() { [[ -z "$(docker port axon-db 2>/dev/null)" ]]; }

echo "== Bab 5: PostgreSQL di Docker =="
check "Container db berstatus healthy"             wait_healthy axon-db 30
check "Volume persisten pg-data ada"               bash -c "docker volume ls -q | grep -Eq 'pg-data$'"
[[ "$(scalar "SELECT count(*) FROM information_schema.tables WHERE table_schema='public' AND table_type='BASE TABLE'")" == 8 ]] \
  && pass "Init script membuat 8 tabel" || fail "Jumlah tabel tidak 8"
[[ "$(scalar 'SELECT count(*) FROM customers')" == 122 ]]     && pass "Data awal: 122 pelanggan"          || fail "Jumlah pelanggan tidak 122"
[[ "$(scalar 'SELECT count(*) FROM order_details')" == 2996 ]] && pass "Data awal: 2.996 detail pesanan"  || fail "Jumlah detail pesanan tidak 2996"
check "PostgreSQL tidak memiliki published port"   no_db_port

echo "-- Least privilege (role $APP)"
check     "Role aplikasi dapat SELECT view v_summary"      app_psql -c "SELECT * FROM v_summary"
check_not "Role aplikasi ditolak SELECT tabel customers"   app_psql -c "SELECT * FROM customers"
check_not "Role aplikasi ditolak membuat tabel (DDL)"      app_psql -c "CREATE TABLE uji_ddl (a int)"
check_not "Role aplikasi ditolak menulis data"             app_psql -c "UPDATE customers SET credit_limit = 0"
check_not "Role aplikasi ditolak membaca tabel log"        app_psql -c "SELECT * FROM logs.fluentbit"
check_not "Password salah ditolak"                         docker compose exec -T -e PGPASSWORD=salah db psql -h 127.0.0.1 -U "$APP" -d "$POSTGRES_DB" -c "SELECT 1"
info "Daftar role: $(psql_admin -tA -c "SELECT string_agg(rolname, ', ' ORDER BY rolname) FROM pg_roles WHERE rolname !~ '^pg_'")"

echo "-- Constraint menolak data tidak valid"
check_not "FK menolak order_details tanpa pesanan induk" psql_admin -c "BEGIN; INSERT INTO order_details VALUES (99999,'S10_1678',1,1.00,1); ROLLBACK;"
check_not "CHECK menolak quantity_ordered negatif"       psql_admin -c "BEGIN; INSERT INTO order_details VALUES (10100,'S10_1678',-5,1.00,9); ROLLBACK;"
check_not "Primary key menolak baris duplikat"           psql_admin -c "BEGIN; INSERT INTO payments SELECT * FROM payments LIMIT 1; ROLLBACK;"
check_not "NOT NULL menolak data tidak lengkap"          psql_admin -c "BEGIN; INSERT INTO offices (office_code) VALUES ('X'); ROLLBACK;"

echo "-- Backup dan restore"
if ./scripts/backup.sh; then pass "Backup dibuat dan checksum tersimpan"; else fail "Backup gagal"; fi
LATEST="$(ls -1t backup/*.dump 2>/dev/null | head -n 1 || true)"
if [[ -n "$LATEST" ]] && ./scripts/restore-test.sh "$LATEST"; then pass "Restore ke database terpisah cocok dengan sumber"; else fail "Restore test gagal"; fi

if [[ "${1:-}" == "--with-restart" ]]; then
  echo "-- Persistensi"
  before="$(scalar 'SELECT count(*) FROM orders')"
  docker compose restart db >/dev/null
  if wait_healthy axon-db 90; then pass "db kembali healthy setelah restart"; else fail "db tidak healthy setelah restart"; fi
  after="$(scalar 'SELECT count(*) FROM orders')"
  [[ "$before" == "$after" ]] && pass "Data tetap ada setelah restart ($after pesanan)" || fail "Data berubah ($before -> $after)"
fi

info "Image db: $(docker image inspect postgres:16-alpine --format '{{index .RepoDigests 0}}' 2>/dev/null || echo 'digest tidak tersedia')"
summary
