# Dashboard Penjualan Axon Classic Cars

Dashboard web hanya-baca (tanpa login) untuk memantau penjualan Axon, berdasarkan README dan PPT "SQL Case Study".
Data disimpan di PostgreSQL (hasil konversi dump MySQL `classicmodels`), disajikan lewat API Node.js, dan diakses melalui Nginx (HTTPS).
Log semua layanan dikumpulkan Fluent Bit ke PostgreSQL dan ringkasannya tampil di dashboard.

```
Browser ──HTTPS──> proxy (Nginx) ──web-net──> backend (Node.js) ──db-net──> db (PostgreSQL)
                      │ file statis                 │                          ▲
                      │ log stdout                  │ log stdout               │ INSERT (role fluentbit_user)
                      └──── Docker fluentd driver ──┴──> fluent-bit (127.0.0.1:24224) ──┘
```

`db-net` bersifat internal (tanpa akses keluar), PostgreSQL tanpa port ke host, dan hanya `proxy` yang membuka port web.

## Struktur proyek

| Lokasi                               | Isi                                                                                                                                             |
| ------------------------------------ | ----------------------------------------------------------------------------------------------------------------------------------------------- |
| `docker-compose.yml`, `.env.example` | Layanan, network, volume, secret, logging driver                                                                                                |
| `nginx/conf/`                        | `default.conf` (proxy, TLS, log JSON), `security-headers.inc`                                                                                   |
| `db/init/`                           | `01-schema.sql`, `02-data.sql`, `03-views.sql`, `04-roles.sh`, `05-logging.sh`, `06-operations.sh` (ubah status pesanan + audit)                |
| `backend/`                           | API Express + `pg` (GET, dan satu POST terbatas untuk ubah status), Dockerfile multi-stage non-root                                             |
| `frontend/`                          | `index.html` (7 halaman), `css/`, `js/router.js` (navigasi satu halaman), `js/widgets/*.js` (satu file per widget), Chart.js lokal di `vendor/` |
| `fluent-bit/`                        | `fluent-bit.conf`, `parsers.conf`                                                                                                               |
| `pgadmin/servers.json`               | Pendaftaran server untuk pgAdmin (opsional)                                                                                                     |
| `queries/analysis.sql`               | Query analisis log                                                                                                                              |
| `scripts/`                           | `setup.sh`, `test-*.sh`, `backup.sh`, `restore-test.sh`, `evidence.sh`, `log-retention.sh`, dll.                                                |

---

## Manual menjalankan

### 1. Prasyarat

- Docker dan Docker Compose v2 (`docker compose version`), serta `openssl` dan `curl`.
- Windows: gunakan **WSL 2** (Ubuntu) dengan integrasi Docker Desktop aktif, simpan proyek di filesystem WSL (mis. `~/axon-dashboard`), dan jalankan semua perintah dari terminal WSL.
- Port 8080, 8443, 24224, 2020 (dan 5050 untuk pgAdmin) harus kosong.

### 2. Persiapan (sekali saja)

```bash
unzip axon-dashboard.zip && cd axon-dashboard
chmod +x ./scripts/setup.sh
./scripts/setup.sh
```

Skrip membuat `.env`, password acak di `secrets/` (admin DB, role aplikasi, role operasional, Fluent Bit, analis log, pgAdmin), `secrets/fluentbit.env`, serta sertifikat TLS self-signed di `certs/`.
Jika muncul `bad interpreter ^M`: `sed -i 's/\r$//' scripts/*.sh db/init/*.sh`.

### 3. Menyalakan semua layanan

```bash
docker compose up -d --build
docker compose ps
```

Tunggu 1-3 menit pada run pertama. Hasil yang benar: `axon-db`, `axon-api`, dan `axon-proxy` berstatus **healthy**, `axon-fluentbit` **running**. Saat pertama kali menyala, database memuat skema, data, view, role, dan schema log dari `db/init/`.

### 4. Membuka dashboard

Buka **https://localhost:8443** (peringatan sertifikat normal untuk self-signed: _Advanced_ lalu _Proceed_).
Cek cepat: `curl -k https://localhost:8443/api/health` harus membalas `{"status":"ok","db":"up",...}`.

Port web terikat ke `127.0.0.1`. Agar bisa diakses dari jaringan/VPS, ubah `BIND_ADDR=0.0.0.0` di `.env`, jalankan `docker compose up -d`, dan batasi dengan firewall.

### Menggunakan dashboard

Dashboard terdiri dari **7 halaman** yang dipilih lewat menu kiri. Mengklik menu **berpindah halaman** (bukan scroll), alamat berubah (`#penjualan`, `#produk`, dst.), dan tombol Back/Forward browser berfungsi. Setiap halaman hanya memuat datanya sendiri.

| Menu                    | Isi                                                                                     |
| ----------------------- | --------------------------------------------------------------------------------------- |
| Ringkasan               | KPI, pesanan per tahun, pesanan menurut status                                          |
| Penjualan               | Pesanan per bulan, pembayaran per tahun                                                 |
| Produk                  | 10 produk teratas, lini produk, vendor, produk belum terjual                            |
| Pelanggan               | Negara, pelanggan teratas, sales representative                                         |
| Operasional             | **Verifikasi pesanan On Hold (Setujui/Tolak)**, riwayat keputusan, pengiriman terlambat |
| Insight dan rekomendasi | Temuan dan rekomendasi otomatis dari data                                               |
| Status sistem           | API, database, dan log terpusat                                                         |

**Mengubah status pesanan (menu Operasional)**

1. Pada tabel "Pesanan menunggu verifikasi", klik **Setujui** atau **Tolak** pada baris pesanan.
2. Isi catatan (opsional), lalu klik **Ya, setujui** / **Ya, tolak**. Klik **Batal** untuk membatalkan.
3. Pesanan keluar dari antrean, KPI "Pesanan On Hold" berkurang, dan keputusan muncul di tabel "Riwayat perubahan status".
4. Salah klik? Pada riwayat, klik **Kembalikan ke Ditahan** (hanya untuk keputusan terakhir pada pesanan tersebut).

| Label di dashboard | Nilai di database (`orders.status`) |
| ------------------ | ----------------------------------- |
| Ditahan            | `On Hold`                           |
| Disetujui          | `Approved`                          |
| Ditolak            | `Rejected`                          |

Hanya perubahan `On Hold ↔ Approved/Rejected` yang diizinkan; pesanan berstatus lain (mis. Shipped) tidak dapat diubah.

### 5. Mengisi panel log terpusat dengan data

Panel "Log terpusat" terisi otomatis dari lalu lintas dashboard (Nginx dan API). Untuk demonstrasi 3 sumber log (INFO/WARN/ERROR):

```bash
./scripts/generate-logs.sh      # 3 container generator, ~20 detik
./scripts/query-logs.sh         # query analisis sebagai role analis (read-only)
```

### 6. Menjalankan uji penerimaan (Bab 4, 5, 6)

```bash
./scripts/test-web.sh           # Bab 4: redirect, TLS, header, isolasi, log
./scripts/test-db.sh            # Bab 5: least privilege, constraint, backup-restore
./scripts/test-logging.sh       # Bab 6: log masuk ke PostgreSQL, JSONB, pemisahan hak
./scripts/test-ops.sh           # fitur ubah status: hak akses, validasi, siklus keputusan, audit
./scripts/test-all.sh           # semuanya sekaligus
```

Opsi uji yang mengganggu layanan sementara: `--with-failure` (web: backend dimatikan), `--with-restart` (db: restart untuk bukti persistensi), serta `./scripts/test-buffering.sh` (db dihentikan ±40 detik untuk uji buffer Fluent Bit). Setiap uji mencetak `[PASS]`/`[FAIL]` dan ringkasan.

### 7. pgAdmin (opsional)

```bash
docker compose --profile tools up -d pgadmin
```

Buka http://localhost:5050, login dengan `PGADMIN_EMAIL` di `.env` dan password di `secrets/pgadmin_password.txt`. Server "Axon PostgreSQL" sudah terdaftar (host `db`, bukan `localhost`); password admin DB ada di `secrets/db_admin_password.txt`.

### 8. Mematikan dan membersihkan

```bash
docker compose down            # hapus container, data tetap ada
docker compose down -v         # hapus container DAN semua data (database dibuat ulang dari db/init)
```

### Upgrade dari versi sebelumnya (sudah pernah `up` sebelum Bab 6 atau fitur ubah status ditambahkan)

Init script hanya berjalan pada volume kosong. `setup.sh` selalu aman diulang (hanya membuat secret yang belum ada). Pilih salah satu:

- **Data lab boleh dihapus:** `./scripts/setup.sh && docker compose down -v && docker compose up -d --build`
- **Data dipertahankan:**
  ```bash
  ./scripts/setup.sh                       # membuat secret baru untuk Fluent Bit dan analis
  docker compose up -d --build             # db dibuat ulang (volume tetap), fluent-bit ikut berjalan
  docker compose exec db sh /docker-entrypoint-initdb.d/05-logging.sh   # idempotent
  docker compose exec db sh /docker-entrypoint-initdb.d/06-operations.sh # fitur ubah status (idempotent)
  ```
  Setelah itu `docker compose up -d --build` lagi agar backend memakai secret role operasional, dan muat ulang browser (Ctrl+F5).

---

## Konsep DevSecOps

### Bab 4 — Web service container: Nginx, reverse proxy, TLS

| Konsep dari bab                     | Penerapan di proyek                                                                                                                        |
| ----------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------ |
| Web service sebagai boundary        | Hanya `proxy` yang punya published port; `backend` dan `db` hanya di network internal                                                      |
| Reverse proxy dan routing eksplisit | `/` file statis, `/api/` ke upstream `axon_api`; route lain 404; hanya GET/HEAD (POST ditolak 403)                                         |
| Header terpercaya                   | `X-Forwarded-For` diisi `$remote_addr` (nilai dari client tidak dipercaya); `X-Request-ID` dibuat Nginx dan diteruskan ke API              |
| TLS dan siklus hidup sertifikat     | TLS 1.2/1.3, SAN `localhost`, key tidak masuk image/repo (`certs/` di-gitignore, mount read-only), HSTS                                    |
| Header keamanan                     | CSP ketat, `X-Frame-Options`, `nosniff`, `Referrer-Policy`, `Permissions-Policy` (satu berkas `security-headers.inc`)                      |
| Failure mode terkendali             | Timeout 3s/10s; backend mati menghasilkan **503 JSON**, bukan halaman error mentah; rate limit menjawab 429                                |
| Liveness vs readiness               | `/healthz` (Nginx hidup) untuk healthcheck proxy; `/api/health` (API + DB siap) untuk backend; `depends_on: service_healthy`               |
| Log akses sebagai evidence          | Format JSON (waktu, request_id, method, path tanpa query, status, durasi, upstream) ke `logs/nginx/access.log` (bind mount) **dan** stdout |
| Konfigurasi sebagai kode            | Semua konfigurasi di Git; `nginx -t` dan `test-web.sh` sebagai uji regresi                                                                 |

Bukti untuk laporan (jalankan lalu screenshot):

```bash
docker compose ps
curl -I http://localhost:8080/                      # 301 ke HTTPS
curl -kI https://localhost:8443/                    # header keamanan + X-Request-ID
openssl s_client -connect localhost:8443 -servername localhost -brief </dev/null
curl --cacert certs/lab.crt https://localhost:8443/api/health      # sukses: SAN cocok
curl --cacert certs/lab.crt --resolve wrong.example:8443:127.0.0.1 https://wrong.example:8443/   # gagal: hostname tidak cocok
curl -kX POST https://localhost:8443/api/summary    # 403
docker compose exec proxy getent hosts db           # kosong: proxy tidak bisa menjangkau db
tail -n 5 logs/nginx/access.log
./scripts/test-web.sh --with-failure
```

Risiko tersisa: sertifikat self-signed tidak dipercaya browser; koneksi proxy-ke-backend memakai HTTP di network privat (bukan end-to-end TLS). Produksi: sertifikat CA tepercaya (ACME), pertimbangkan TLS internal.

### Bab 5 — PostgreSQL di Docker

| Konsep dari bab                      | Penerapan di proyek                                                                                                                                                                                      |
| ------------------------------------ | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Data sebagai aset persisten          | Named volume `pg-data`; volume bukan backup                                                                                                                                                              |
| Init script hanya saat volume kosong | `db/init/01..05`; perubahan berikutnya lewat migrasi (lihat bagian Upgrade)                                                                                                                              |
| Healthcheck                          | `pg_isready` dengan `start_period`; service lain menunggu `service_healthy`                                                                                                                              |
| Least privilege                      | Role terpisah: admin (`axon_admin`), aplikasi (`axon_app`: hanya SELECT view `v_*`, transaksi read-only, `statement_timeout` 5s), Fluent Bit (hanya INSERT log), analis (`log_reader`: hanya SELECT log) |
| Secret                               | Password sebagai Docker secret (file di `/run/secrets`), bukan di compose, Dockerfile, atau image; `.env` hanya konfigurasi non-rahasia                                                                  |
| Network                              | DB tanpa `ports`, `db-net` internal; pgAdmin hanya di `127.0.0.1:5050` dan profil opsional                                                                                                               |
| Constraint sebagai kontrol           | PK, FK, `CHECK (quantity_ordered > 0)`, NOT NULL; diuji menolak data tidak valid                                                                                                                         |
| Backup yang terbukti                 | `backup.sh` (pg_dump custom, UTC, `test -s`, SHA-256) dan `restore-test.sh` (restore ke database terpisah, bandingkan jumlah baris, ukur waktu)                                                          |

Bukti untuk laporan:

```bash
docker compose exec db psql -U axon_admin -d axon -c '\dt'
docker compose exec db psql -U axon_admin -d axon -c '\du'
# ditolak (least privilege):
docker compose exec -e PGPASSWORD="$(cat secrets/app_db_password.txt)" db psql -h 127.0.0.1 -U axon_app -d axon -c 'SELECT * FROM customers;'
# berhasil:
docker compose exec -e PGPASSWORD="$(cat secrets/app_db_password.txt)" db psql -h 127.0.0.1 -U axon_app -d axon -c 'SELECT * FROM v_summary;'
./scripts/backup.sh
./scripts/restore-test.sh backup/axon-<stempel>.dump
./scripts/test-db.sh --with-restart
```

Tujuan pemulihan (isi sesuai kebutuhan): **RPO** = jarak antar backup (mis. harian = kehilangan data maksimal 24 jam); **RTO** = waktu yang dicetak `restore-test.sh`. Jadwalkan backup (contoh cron: `0 1 * * * cd /path/axon-dashboard && ./scripts/backup.sh`), salin dump ke lokasi lain, dan enkripsi untuk produksi.

Risiko tersisa: tag `postgres:16-alpine` dapat berubah; pin digest (`image@sha256:...`) setelah stabil. Upgrade major version memerlukan backup dan uji pada salinan data.

### Bab 6 — Centralized logging: Fluent Bit dan PostgreSQL

Alur: container menulis log ke stdout → **Docker fluentd logging driver** (dijalankan Docker Engine, tujuan `127.0.0.1:24224`) → **Fluent Bit** (parser JSON, buffer disk) → tabel `logs.fluentbit` (`tag`, `time`, `data JSONB`).

| Konsep dari bab                     | Penerapan di proyek                                                                                                                                                          |
| ----------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Log terstruktur dan correlation ID  | Nginx dan API menulis JSON (`ts`, `level`, `service`, `request_id`, `method`, `path`, `status`); `request_id` sama di Nginx dan API untuk menelusuri satu request            |
| Pipeline input-parser-filter-output | `forward` → filter `parser` (angkat field JSON, record non-JSON tetap disimpan) → output `pgsql`                                                                             |
| Backpressure dan buffering          | `storage.type filesystem` (volume `flb-storage`), `Retry_Limit False`, `storage.total_limit_size 256M`; `fluentd-async: true` agar container tetap start saat collector mati |
| PostgreSQL sebagai backend log      | JSONB + indeks waktu, tag, dan GIN; view `logs.recent_logs`                                                                                                                  |
| Pemisahan credential                | `fluentbit_user` (INSERT), `log_reader` (SELECT), `axon_app` tidak bisa membaca tabel log; dashboard hanya memakai view agregat tanpa alamat IP                              |
| Minimisasi data dan secret          | Path tanpa query string, tidak ada header/body/secret di log; uji canary pada `test-logging.sh`                                                                              |
| Monitoring collector                | `http://127.0.0.1:2020/api/v1/health` dan `/api/v1/metrics` (hanya loopback)                                                                                                 |
| Retensi eksplisit                   | `scripts/log-retention.sh [hari]` (default 7 hari, hapus bertahap + VACUUM)                                                                                                  |
| Pengujian kegagalan                 | `test-buffering.sh`: db dihentikan, event ditahan, lalu masuk setelah db pulih                                                                                               |

Bukti untuk laporan:

```bash
./scripts/generate-logs.sh && sleep 25
./scripts/query-logs.sh                                  # distribusi per tag, event terbaru, per menit
curl -fsS http://127.0.0.1:2020/api/v1/health
curl -fsS http://127.0.0.1:2020/api/v1/metrics
docker compose exec -e PGPASSWORD="$(cat secrets/log_reader_password.txt)" db \
  psql -h 127.0.0.1 -U log_reader -d axon -c 'TABLE logs.recent_logs;'
./scripts/test-logging.sh
./scripts/test-buffering.sh
```

Menelusuri satu request: ambil `X-Request-ID` dari `curl -kI https://localhost:8443/api/summary`, lalu jalankan query nomor 6 di `queries/analysis.sql`.

Batasan yang perlu dijelaskan di laporan:

- Pengiriman bersifat **at-least-once**: retry dapat menghasilkan duplikat; buffer penuh atau proses dihentikan paksa tetap dapat menghilangkan event.
- Container `db` memakai driver `local` (rotasi 10 MB x 3), bukan fluentd, agar tidak ada ketergantungan melingkar (Fluent Bit membutuhkan db).
- Role Fluent Bit memiliki hak `CREATE` pada schema `logs` karena plugin dapat membuat tabel; cabut setelah schema stabil dan uji ulang.
- Fluent Bit tidak memiliki healthcheck Docker (image tanpa shell); status dipantau lewat endpoint `:2020`.
- PostgreSQL cocok untuk skala lab; untuk volume besar pertimbangkan Loki, OpenSearch, atau ClickHouse.

---

### Fitur ubah status pesanan: kontrol keamanan

Dashboard sebelumnya hanya-baca. Satu jalur tulis ditambahkan dengan lapisan kontrol berikut:

| Lapisan       | Kontrol                                                                                                                                                                                                                                                       |
| ------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Nginx         | Hanya `POST /api/orders/<angka>/status` yang boleh menulis; route lain tetap GET/HEAD; body maks. 2 KB; rate limit 2 req/detik (burst 5)                                                                                                                      |
| API           | Header `X-Requested-With` wajib, `Content-Type: application/json`, `Origin` harus sama dengan Host (perlindungan CSRF), validasi nomor pesanan, status (whitelist), dan catatan (maks. 200 karakter, karakter kontrol dibuang), rate limit 20 perubahan/menit |
| Database      | Role terpisah `axon_ops` tanpa hak tabel: hanya `EXECUTE` pada fungsi `change_order_status()`; role baca-saja `axon_app` tidak dapat memanggilnya                                                                                                             |
| Aturan bisnis | Fungsi mengunci baris pesanan (`FOR UPDATE`) dan hanya mengizinkan `On Hold → Approved/Rejected` dan sebaliknya; selain itu dijawab 409                                                                                                                       |
| Audit         | Setiap perubahan dicatat di `ops.order_status_log` (status lama/baru, catatan, `request_id`, waktu) dan di log aplikasi (`order_status_changed`) yang masuk ke Fluent Bit                                                                                     |
| Pengujian     | `scripts/test-ops.sh` dan bagian "Route tulis" di `scripts/test-web.sh`                                                                                                                                                                                       |

**Risiko tersisa yang harus dijelaskan di laporan:** dashboard tanpa login, sehingga siapa pun yang dapat menjangkau alamat dashboard dapat menyetujui atau menolak pesanan. Karena itu port web default hanya terbuka di `127.0.0.1`. Sebelum `BIND_ADDR=0.0.0.0` atau dipakai di jaringan sungguhan, tambahkan autentikasi (mis. Basic Auth di Nginx atau SSO) dan identitas pengguna pada audit.

---

## Laporan dan evidence

```bash
./scripts/evidence.sh --run-tests      # hasil: reports/evidence-<UTC>/ + SHA256SUMS
```

Berkas yang dikumpulkan: manifest (commit, versi Docker), `compose ps`, konfigurasi efektif (password disamarkan), digest image, network dan volume, sertifikat dan handshake TLS, header, role dan hak akses DB, jumlah baris, backup + checksum, metrik Fluent Bit, dan hasil uji. Tiap laporan bab (PDF maks. 5 halaman) berisi: screenshot `docker compose ps`, hasil curl/browser/query, satu masalah beserta diagnosisnya, risiko keamanan/operasional, dan rekomendasi untuk lingkungan production-like.

## Catatan akurasi data

Query "On Hold" di PPT menggabungkan tabel `payments`, sehingga jumlah produk dan nilai pesanan berlipat. View `v_on_hold_orders` tidak memakai join itu (mis. pesanan 10334: 6 produk, US$ 23.014,17).

## Troubleshooting

| Gejala                                                                                | Tindakan                                                                                                                                          |
| ------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------- |
| Tombol Setujui/Tolak menampilkan "Fitur ubah status belum dikonfigurasi"              | Secret/variabel role operasional belum ada: jalankan `./scripts/setup.sh`, `docker compose up -d --build`, dan `06-operations.sh` (lihat Upgrade) |
| Tombol Setujui/Tolak menampilkan "header keamanan tidak ada" atau "permission denied" | Muat ulang browser dengan Ctrl+F5 (JavaScript lama di cache); pastikan role `axon_ops` dibuat (`\du`)                                             |
| Panel menulis "Data tidak dapat dimuat"                                               | `docker compose logs backend db`; cek `docker compose ps`                                                                                         |
| `port is already allocated`                                                           | Ubah `HTTPS_PORT`/`HTTP_PORT` di `.env` (24224 dan 2020 harus kosong; hentikan stack lain)                                                        |
| Panel log kosong                                                                      | `curl http://127.0.0.1:2020/api/v1/health`; `docker compose logs fluent-bit`; jalankan `./scripts/generate-logs.sh`                               |
| Fluent Bit: `unknown configuration property`                                          | Pakai image 4.2.8 dan konfigurasi bawaan (tanpa `Schema`/`Timestamp_Key`)                                                                         |
| Galat `relation fluentbit does not exist`                                             | `docker compose exec db psql -U axon_admin -d axon -c '\dt logs.*'`; jalankan ulang `05-logging.sh`                                               |
| Container gagal start karena logging driver                                           | Pastikan `fluent-bit` berjalan dan port 127.0.0.1:24224 terbuka; Docker Desktop: gunakan WSL 2                                                    |
| Init script tidak berjalan setelah diedit                                             | Hanya jalan pada volume kosong: `docker compose down -v` (hapus data lab) atau jalankan skrip manual (lihat Upgrade)                              |
| Nginx tidak bisa membaca sertifikat/log                                               | Jalankan ulang `./scripts/setup.sh` (mengatur izin file), lalu `docker compose up -d`                                                             |
| `permission denied` saat backup                                                       | Pastikan folder `backup/` dapat ditulis user Anda                                                                                                 |
| Record log ganda                                                                      | Perilaku at-least-once saat retry; deduplikasi memakai `request_id`                                                                               |

## Sebelum dibawa ke produksi

Sertifikat dari CA tepercaya, pin digest image, secret manager (bukan file lokal), enkripsi dan salinan backup di lokasi lain, TLS untuk koneksi DB dan log Forward bila melewati jaringan tidak tepercaya, firewall untuk port 24224/2020, autentikasi dashboard bila data bersifat sensitif, serta pemindaian image dan CI/CD (bab selanjutnya).
