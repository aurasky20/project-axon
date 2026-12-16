#!/usr/bin/env bash
# Bab 6: bukti buffering. PostgreSQL dihentikan sementara; event yang dihasilkan selama itu harus
# masuk setelah database pulih. Pembuktian skala lab, BUKAN jaminan exactly-once (duplikasi/kehilangan tetap mungkin).
# Perhatian: dashboard tidak dapat memuat data selama db berhenti (~40 detik).
source "$(dirname "$0")/lib.sh"
READER="${LOG_READER_USER:-log_reader}"
count_rows() { psql_as "$READER" log_reader_password.txt -tA -c 'SELECT count(*) FROM logs.fluentbit' | tr -d '[:space:]'; }

before="$(count_rows)"
info "Jumlah event awal: $before"

docker compose stop db >/dev/null
docker compose --profile logtest up -d --force-recreate generator-auth generator-api generator-worker >/dev/null
info "PostgreSQL berhenti; generator berjalan 25 detik"
sleep 25
docker compose start db >/dev/null
wait_healthy axon-db 90 || { fail "PostgreSQL tidak kembali healthy"; summary; exit 1; }

for ((i = 0; i < 60; i++)); do
  after="$(count_rows 2>/dev/null || echo 0)"
  if [[ "${after:-0}" -gt "$before" ]]; then
    pass "Event tertahan di buffer lalu terkirim: $before -> $after (+$((after - before)))"
    summary; exit $?
  fi
  sleep 2
done
fail "Tidak ada event baru setelah PostgreSQL pulih. Periksa: docker compose logs --tail 200 fluent-bit"
summary
