#!/bin/sh
# Bab 6: penyimpanan log terpusat di PostgreSQL (schema "logs").
# Idempotent: aman dijalankan ulang pada database yang sudah ada:
#   docker compose exec db sh /docker-entrypoint-initdb.d/05-logging.sh
# Role terpisah (least privilege):
#   fluentbit_user : menulis log (INSERT)   | log_reader : analis, hanya SELECT
set -e

FB_PASS="$(cat /run/secrets/fluentbit_db_password)"
RD_PASS="$(cat /run/secrets/log_reader_password)"

psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" \
     -v fb_user="${FLUENTBIT_DB_USER:-fluentbit_user}" -v fb_pass="$FB_PASS" \
     -v rd_user="${LOG_READER_USER:-log_reader}" -v rd_pass="$RD_PASS" \
     -v app_user="$APP_DB_USER" -v db_name="$POSTGRES_DB" <<'EOSQL'

-- ---------- role ----------
SELECT format('CREATE ROLE %I LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE CONNECTION LIMIT 5', :'fb_user')
WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = :'fb_user')
\gexec
SELECT format('CREATE ROLE %I LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE CONNECTION LIMIT 5', :'rd_user')
WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = :'rd_user')
\gexec
SELECT format('ALTER ROLE %I PASSWORD %L', :'fb_user', :'fb_pass') \gexec
SELECT format('ALTER ROLE %I PASSWORD %L', :'rd_user', :'rd_pass') \gexec
ALTER ROLE :"rd_user" SET default_transaction_read_only = on;
ALTER ROLE :"rd_user" SET statement_timeout = '10s';

-- ---------- schema dan tabel log (kontrak plugin pgsql Fluent Bit: tag, time, data) ----------
CREATE SCHEMA IF NOT EXISTS logs;
REVOKE ALL ON SCHEMA logs FROM PUBLIC;

CREATE TABLE IF NOT EXISTS logs.fluentbit (
  tag  TEXT NOT NULL,
  time TIMESTAMP WITHOUT TIME ZONE NOT NULL,
  data JSONB NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_fluentbit_time     ON logs.fluentbit (time DESC);
CREATE INDEX IF NOT EXISTS idx_fluentbit_tag      ON logs.fluentbit (tag);
CREATE INDEX IF NOT EXISTS idx_fluentbit_data_gin ON logs.fluentbit USING GIN (data);

CREATE OR REPLACE VIEW logs.recent_logs AS
SELECT time, tag,
       replace(data ->> 'container_name', '/', '') AS container_name,
       data ->> 'source' AS source,
       left(coalesce(data ->> 'log', data::text), 200) AS log_preview
FROM logs.fluentbit
ORDER BY time DESC
LIMIT 100;

-- ---------- hak akses ----------
SELECT format('ALTER ROLE %I IN DATABASE %I SET search_path TO logs, public', :'fb_user', :'db_name') \gexec
GRANT CONNECT ON DATABASE :"db_name" TO :"fb_user", :"rd_user";
-- CREATE pada schema dibutuhkan plugin untuk bootstrap tabel; cabut setelah schema stabil bila memungkinkan
GRANT USAGE, CREATE ON SCHEMA logs TO :"fb_user";
GRANT USAGE ON SCHEMA logs TO :"rd_user";
GRANT SELECT, INSERT ON logs.fluentbit TO :"fb_user";
GRANT SELECT ON logs.fluentbit, logs.recent_logs TO :"rd_user";

-- ---------- view agregat untuk dashboard (tanpa alamat IP / data sensitif) ----------
CREATE OR REPLACE VIEW public.v_log_by_service AS
SELECT replace(data ->> 'container_name', '/', '') AS service,
       COUNT(*)::int AS total_events,
       COUNT(*) FILTER (WHERE time > now() - interval '1 hour')::int AS last_hour,
       COUNT(*) FILTER (WHERE lower(coalesce(data ->> 'level', data ->> 'severity', '')) IN ('error', 'critical')
                           OR (data ->> 'status') ~ '^5')::int AS error_events,
       to_char(max(time), 'YYYY-MM-DD"T"HH24:MI:SS"Z"') AS last_event
FROM logs.fluentbit
GROUP BY 1
ORDER BY total_events DESC;

CREATE OR REPLACE VIEW public.v_log_per_minute AS
SELECT to_char(date_trunc('minute', time), 'YYYY-MM-DD"T"HH24:MI:SS"Z"') AS minute,
       COUNT(*)::int AS total_events
FROM logs.fluentbit
WHERE time > now() - interval '10 minutes'
GROUP BY date_trunc('minute', time)
ORDER BY date_trunc('minute', time);

CREATE OR REPLACE VIEW public.v_log_issues AS
SELECT to_char(f.time, 'YYYY-MM-DD"T"HH24:MI:SS"Z"') AS time,
       replace(f.data ->> 'container_name', '/', '') AS service,
       CASE WHEN (f.data ->> 'status') ~ '^5' THEN 'error'
            ELSE lower(coalesce(f.data ->> 'level', f.data ->> 'severity', 'unknown')) END AS level,
       left(coalesce(f.data ->> 'msg', f.data ->> 'event',
                     NULLIF(concat_ws(' ', f.data ->> 'method', f.data ->> 'path', f.data ->> 'status'), ''),
                     f.data ->> 'log'), 160) AS message
FROM logs.fluentbit f
WHERE lower(coalesce(f.data ->> 'level', f.data ->> 'severity', '')) IN ('error', 'critical', 'warn', 'warning')
   OR (f.data ->> 'status') ~ '^[45]'
ORDER BY f.time DESC
LIMIT 10;

GRANT SELECT ON public.v_log_by_service, public.v_log_per_minute, public.v_log_issues TO :"app_user";
EOSQL
