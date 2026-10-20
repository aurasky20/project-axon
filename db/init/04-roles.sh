#!/bin/sh
# Membuat role aplikasi dengan hak minimum (least privilege):
#  - hanya boleh LOGIN dan SELECT pada view v_* (bukan tabel dasar)
#  - transaksi read-only dan statement_timeout 5 detik
# Password dibaca dari Docker secret, tidak pernah ditulis di image atau repo.
set -e

APP_PASS="$(cat /run/secrets/app_db_password)"

psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" \
     -v app_user="$APP_DB_USER" -v app_pass="$APP_PASS" -v db_name="$POSTGRES_DB" <<'EOSQL'

CREATE ROLE :"app_user" LOGIN PASSWORD :'app_pass'
  NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION CONNECTION LIMIT 10;

ALTER ROLE :"app_user" SET statement_timeout = '5s';
ALTER ROLE :"app_user" SET default_transaction_read_only = on;

REVOKE ALL ON SCHEMA public FROM PUBLIC;
REVOKE ALL ON ALL TABLES IN SCHEMA public FROM PUBLIC;
REVOKE CONNECT ON DATABASE :"db_name" FROM PUBLIC;

GRANT CONNECT ON DATABASE :"db_name" TO :"app_user";
GRANT USAGE ON SCHEMA public TO :"app_user";

-- Beri SELECT hanya pada view dashboard
SELECT format('GRANT SELECT ON public.%I TO %I', table_name, :'app_user')
FROM information_schema.views
WHERE table_schema = 'public'
\gexec

EOSQL
