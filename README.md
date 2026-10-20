# Dashboard Penjualan Axon Classic Cars

Dashboard web hanya-baca (tanpa login) untuk memantau penjualan Axon, berdasarkan README dan PPT "SQL Case Study".
Data disimpan di PostgreSQL (hasil konversi dump MySQL `classicmodels`), disajikan lewat API Node.js, dan diakses melalui Nginx (HTTPS).

```
Browser ──HTTPS 8443──> proxy (Nginx) ──web-net──> backend (Node.js) ──db-net──> db (PostgreSQL)
                         │ file statis dashboard                         (db-net internal, tanpa port ke host)
```

## Struktur

| Folder        | Isi                                                                                                                             |
| ------------- | ------------------------------------------------------------------------------------------------------------------------------- |
| `db/init/`    | `01-schema.sql`, `02-data.sql` (hasil konversi), `03-views.sql` (view tiap widget), `04-roles.sh` (role `axon_app` hak minimum) |
| `backend/`    | API Express + `pg`, Dockerfile multi-stage, user non-root                                                                       |
| `frontend/`   | `index.html`, `css/`, `js/widgets/*.js` (satu file per widget), Chart.js lokal di `vendor/`                                     |
| `nginx/conf/` | Reverse proxy, TLS, header keamanan, rate limit                                                                                 |
| `scripts/`    | `setup.sh`, `backup.sh`, `verify-restore.sh`, `convert_mysql_dump.py`                                                           |

## Menjalankan

Prasyarat: Docker + Docker Compose, `openssl`, shell bash (Linux/macOS/WSL).

```bash
./scripts/setup.sh                 # .env, secret acak, sertifikat self-signed
docker compose up -d --build
docker compose ps                  # db, backend, proxy harus (healthy)
```

Buka https://localhost:8443 (peringatan sertifikat normal untuk self-signed). pgAdmin opsional:
`docker compose --profile tools up -d`, lalu http://localhost:5050 (password di `secrets/pgadmin_password.txt`).

Data diubah dari dump baru: `python3 scripts/convert_mysql_dump.py dump.sql db/init/02-data.sql`, lalu `docker compose down -v` dan `up` lagi (init script hanya jalan saat volume kosong).

## Widget dashboard (sesuai PPT)

Ringkasan KPI, pesanan per tahun/bulan, pembayaran per tahun, status pesanan, 10 produk teratas, lini produk, vendor, produk belum pernah dipesan, 5 negara pelanggan terbanyak, 5 pelanggan teratas, pelanggan per sales rep, pesanan On Hold, 5 pengiriman terlama, insight dan rekomendasi (dibuat dari data langsung), serta status sistem (API, database, jumlah baris tabel). Data diperbarui otomatis tiap 60 detik.

Catatan akurasi: query "On Hold" di PPT menggabungkan tabel `payments`, sehingga jumlah produk dan nilai pesanan berlipat. View `v_on_hold_orders` tidak memakai join itu, jadi angkanya lebih kecil dan benar (mis. pesanan 10334: 6 produk, US$ 23.014,17).

## Langkah DevSecOps (Bab 1-5)

### Bab 1: Fondasi dan kerangka DevSecOps

1. Buat repositori Git, commit awal, tambahkan `.gitignore` (sudah menolak `.env`, `secrets/`, `certs/`, `backup/`).
2. Susun daftar aset dan ancaman sederhana lalu catat kontrol yang dipakai:

| Ancaman                      | Kontrol di proyek ini                                        |
| ---------------------------- | ------------------------------------------------------------ |
| Database terbuka ke jaringan | Tanpa `ports` pada db, `db-net` bersifat internal            |
| Kebocoran password           | Docker secret (file), bukan di Dockerfile atau repo          |
| Akun aplikasi terlalu kuat   | Role `axon_app`: hanya SELECT pada view, transaksi read-only |
| Penyadapan trafik            | TLS di Nginx, HSTS                                           |
| XSS / clickjacking           | CSP ketat, `X-Frame-Options`, teks UI lewat `textContent`    |
| Penyalahgunaan API           | Hanya GET, rate limit Nginx + Express, `helmet`              |
| Kehilangan data              | Volume persisten, `backup.sh`, `verify-restore.sh`           |

3. Terapkan prinsip shift-left: semua konfigurasi (compose, Nginx, SQL) disimpan di Git dan di-review sebelum merge.

### Bab 2: Docker

```bash
docker --version && docker compose version
docker run --rm hello-world
```

Simpan screenshot hasilnya. Di proyek ini container dikeraskan: `USER node`, `read_only: true`, `cap_drop: [ALL]`, `no-new-privileges`, batas memori dan PID.

### Bab 3: Network, volume, Compose

1. `docker compose up -d --build`
2. Bukti isolasi network:
   ```bash
   docker network ls
   docker compose exec proxy wget -qO- http://backend:3000/api/health   # berhasil
   docker compose exec proxy getent hosts db                            # tidak ditemukan (beda network)
   docker volume ls                                                     # axon-dashboard_pg-data
   ```
3. Bukti persistensi: `docker compose restart db`, data dashboard tetap ada.

### Bab 4: Web service, reverse proxy, TLS

```bash
curl -kI https://localhost:8443                 # header keamanan
curl -I  http://localhost:8080                  # 301 ke HTTPS
curl -k  https://localhost:8443/api/health
curl -kX POST https://localhost:8443/api/summary   # 403/405 (hanya GET)
tail -f logs/nginx/access.log
openssl s_client -connect localhost:8443 -brief </dev/null
```

Catat identitas sertifikat, masa berlaku, dan hasil redirect. Sertifikat self-signed hanya untuk lab; di produksi pakai CA tepercaya (Let's Encrypt).

### Bab 5: PostgreSQL di Docker

```bash
docker compose exec db psql -U axon_admin -d axon -c '\dt'
docker compose exec db psql -U axon_admin -d axon -c "SELECT COUNT(*) FROM order_details;"
# bukti least privilege (harus ditolak):
docker compose exec -e PGPASSWORD="$(cat secrets/app_db_password.txt)" db psql -U axon_app -d axon -c "SELECT * FROM customers;"
# bukti berhasil:
docker compose exec -e PGPASSWORD="$(cat secrets/app_db_password.txt)" db psql -U axon_app -d axon -c "SELECT * FROM v_summary;"
./scripts/backup.sh
./scripts/verify-restore.sh backup/axon-<stempel>.dump
```

Jangan jalankan `docker compose down -v` kecuali memang ingin menghapus data.

### Laporan tiap bab

Sertakan `docker compose ps`, hasil curl/browser, dan cuplikan log atau query. Tulis satu masalah beserta diagnosisnya, risiko keamanan yang relevan, dan rekomendasi untuk lingkungan produksi (mis. pin digest image, TLS dari CA tepercaya, secret manager, enkripsi backup).

## Troubleshooting singkat

| Gejala                               | Tindakan                                                                   |
| ------------------------------------ | -------------------------------------------------------------------------- |
| Init script tidak jalan              | Volume lama masih ada: `docker compose down -v` (hapus data lab) lalu `up` |
| `backend` tidak healthy              | `docker compose logs backend db`; cek `secrets/app_db_password.txt`        |
| Nginx gagal baca sertifikat atau log | Jalankan ulang `./scripts/setup.sh` (mengatur izin file)                   |
| Port 8080/8443 terpakai              | Ubah `HTTP_PORT`/`HTTPS_PORT` di `.env`                                    |
