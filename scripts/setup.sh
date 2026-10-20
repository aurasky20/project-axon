#!/usr/bin/env bash
# Persiapan awal: .env, secret acak, dan sertifikat TLS self-signed (khusus lab).
set -euo pipefail
cd "$(dirname "$0")/.."

[ -f .env ] || cp .env.example .env

mkdir -p secrets certs backup logs/nginx
chmod 700 secrets

gen() { # gen <file> : buat password acak 24 karakter bila belum ada
  if [ ! -s "secrets/$1" ]; then
    openssl rand -base64 24 | tr -d '\n=+/' | cut -c1-24 > "secrets/$1"
    chmod 644 "secrets/$1"   # harus terbaca user non-root di dalam container
    echo "secret dibuat: secrets/$1"
  fi
}
gen db_admin_password.txt
gen app_db_password.txt
gen pgadmin_password.txt

if [ ! -f certs/lab.crt ]; then
  openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
    -keyout certs/lab.key -out certs/lab.crt \
    -subj "/CN=localhost/O=Axon DevSecOps Lab" \
    -addext "subjectAltName=DNS:localhost,IP:127.0.0.1"
  chmod 600 certs/lab.key
  chmod 644 certs/lab.crt
  echo "sertifikat dibuat: certs/lab.crt"
fi

chmod 777 logs/nginx   # folder log (non-rahasia) harus bisa ditulis proxy yang tanpa DAC_OVERRIDE
chmod +x db/init/04-roles.sh scripts/*.sh
echo "Selesai. Jalankan: docker compose up -d --build"
