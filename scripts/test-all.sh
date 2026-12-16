#!/usr/bin/env bash
# Menjalankan seluruh uji Bab 4, 5, 6 dan fitur ubah status pesanan. Opsi disalurkan: --with-failure (web), --with-restart (db).
cd "$(dirname "$0")/.." || exit 1
status=0
./scripts/test-web.sh     "$([[ " $* " == *" --with-failure "* ]] && echo --with-failure)" || status=1
./scripts/test-db.sh      "$([[ " $* " == *" --with-restart "* ]] && echo --with-restart)" || status=1
./scripts/test-logging.sh || status=1
./scripts/test-ops.sh || status=1
echo "========================================="
[[ "$status" -eq 0 ]] && echo "SEMUA UJI LULUS" || echo "ADA UJI YANG GAGAL (lihat [FAIL] di atas)"
exit "$status"
