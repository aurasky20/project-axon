#!/usr/bin/env bash
# Mengumpulkan bukti (evidence) untuk laporan praktikum ke reports/evidence-<UTC>/ beserta SHA256SUMS.
# Pemakaian: scripts/evidence.sh [--run-tests]
# Konfigurasi hasil `docker compose config` disamarkan (password tidak ditulis ke berkas bukti).
set -Eeuo pipefail
cd "$(dirname "$0")/.."
[[ -f .env ]] || { echo "[FAIL] File .env tidak ditemukan." >&2; exit 1; }
set -a; source .env; set +a

OUT="reports/evidence-$(date -u +%Y%m%dT%H%M%SZ)"
mkdir -p "$OUT"
run() { # run <nama-berkas> perintah...   (kegagalan dicatat, tidak menghentikan skrip)
  local file="$1"; shift
  { echo "\$ $*"; "$@"; } > "$OUT/$file" 2>&1 || echo "[catatan] perintah keluar dengan kode non-nol" >> "$OUT/$file"
}
redact() { sed -E 's/(PASSWORD[A-Z_]*: ).*/\1[DISAMARKAN]/'; }

{
  echo "waktu_utc: $(date -u +%FT%TZ)"
  echo "host: $(uname -srm)"
  echo "git_commit: $(git rev-parse --short HEAD 2>/dev/null || echo 'bukan repositori git')"
  echo "git_status_bersih: $([[ -z "$(git status --porcelain 2>/dev/null)" ]] && echo ya || echo tidak)"
  docker version --format 'docker: {{.Server.Version}}' 2>/dev/null || true
  docker compose version 2>/dev/null || true
} > "$OUT/manifest.txt"

run compose-ps.txt         docker compose ps --all
docker compose config 2>&1 | redact > "$OUT/compose-config.yml" || true
run image-digests.txt      bash -c 'for img in $(docker compose config --images | sort -u); do echo "$img -> $(docker image inspect "$img" --format "{{index .RepoDigests 0}}" 2>/dev/null || echo "digest lokal belum tersedia (image dibangun lokal)")"; done'
run networks.txt           bash -c 'docker network ls --filter name=axon-dashboard; for n in $(docker network ls --filter name=axon-dashboard -q); do docker network inspect "$n" --format "{{.Name}} internal={{.Internal}} containers={{range .Containers}}{{.Name}} {{end}}"; done'
run volumes.txt            docker volume ls --filter name=axon-dashboard
run ports.txt              docker compose ps --format '{{.Service}} | {{.Ports}}'
run nginx-config-test.txt  docker compose exec -T proxy nginx -t
run tls-certificate.txt    openssl x509 -in certs/lab.crt -noout -subject -issuer -dates -ext subjectAltName
run tls-handshake.txt      bash -c "echo | timeout 10 openssl s_client -connect localhost:${HTTPS_PORT:-8443} -servername localhost -brief 2>&1"
run http-headers.txt       curl -ksI "https://localhost:${HTTPS_PORT:-8443}/"
run api-health.txt         curl -ks "https://localhost:${HTTPS_PORT:-8443}/api/health"
run nginx-access-tail.txt  tail -n 20 logs/nginx/access.log
run db-roles.txt           docker compose exec -T db psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -c '\du'
run db-table-counts.txt    docker compose exec -T db psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -c "SELECT * FROM v_table_rowcounts ORDER BY 1"
run db-privileges.txt      docker compose exec -T db psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -c '\dp public.v_summary' -c '\dp public.customers' -c '\dp logs.fluentbit'
run fluentbit-health.txt   curl -fsS http://127.0.0.1:2020/api/v1/health
run fluentbit-metrics.txt  curl -fsS http://127.0.0.1:2020/api/v1/metrics
run log-summary.txt        docker compose exec -T db psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -c 'SELECT * FROM v_log_by_service'
run order-status-audit.txt docker compose exec -T db psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -c 'SELECT * FROM v_order_status_log'
run backups.txt            bash -c 'ls -l backup/ 2>/dev/null; cd backup 2>/dev/null && sha256sum --check *.sha256 2>&1'

if [[ "${1:-}" == "--run-tests" ]]; then
  ./scripts/test-all.sh > "$OUT/hasil-uji.txt" 2>&1 || true
fi

( cd "$OUT" && sha256sum -- * > SHA256SUMS )
echo "[PASS] Evidence tersimpan di $OUT ($(ls "$OUT" | wc -l) berkas, termasuk SHA256SUMS)"
