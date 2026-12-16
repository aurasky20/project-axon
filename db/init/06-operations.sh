#!/bin/sh
# Operasional: mengubah status pesanan dari dashboard (On Hold -> Approved/Rejected, dan sebaliknya).
# Idempotent: aman dijalankan ulang pada database yang sudah ada:
#   docker compose exec db sh /docker-entrypoint-initdb.d/06-operations.sh
# Kontrol keamanan:
#   - role terpisah axon_ops: TIDAK punya hak tabel, hanya EXECUTE pada fungsi change_order_status()
#   - fungsi memvalidasi transisi status dan mengunci baris pesanan (FOR UPDATE)
#   - setiap perubahan dicatat di ops.order_status_log (audit, termasuk request_id)
set -e

OPS_PASS="$(cat /run/secrets/ops_db_password)"

psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" \
     -v ops_user="${OPS_DB_USER:-axon_ops}" -v ops_pass="$OPS_PASS" \
     -v app_user="$APP_DB_USER" -v db_name="$POSTGRES_DB" <<'EOSQL'

-- ---------- role penulis terbatas ----------
SELECT format('CREATE ROLE %I LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION CONNECTION LIMIT 5', :'ops_user')
WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = :'ops_user')
\gexec
SELECT format('ALTER ROLE %I PASSWORD %L', :'ops_user', :'ops_pass') \gexec
ALTER ROLE :"ops_user" SET statement_timeout = '5s';

-- ---------- tabel audit ----------
CREATE SCHEMA IF NOT EXISTS ops;
REVOKE ALL ON SCHEMA ops FROM PUBLIC;

CREATE TABLE IF NOT EXISTS ops.order_status_log (
  id           BIGSERIAL PRIMARY KEY,
  order_number INTEGER     NOT NULL REFERENCES public.orders (order_number),
  old_status   VARCHAR(15) NOT NULL,
  new_status   VARCHAR(15) NOT NULL,
  note         VARCHAR(200),
  request_id   VARCHAR(64),
  changed_at   TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_status_log_time  ON ops.order_status_log (changed_at DESC);
CREATE INDEX IF NOT EXISTS idx_status_log_order ON ops.order_status_log (order_number);

-- ---------- fungsi perubahan status ----------
-- Transisi yang diizinkan: On Hold -> Approved | Rejected, dan Approved | Rejected -> On Hold (kembalikan).
-- SQLSTATE: 22023 status tidak valid, P0002 pesanan tidak ada, AX001 transisi tidak diizinkan.
CREATE OR REPLACE FUNCTION public.change_order_status(p_order integer, p_new text, p_note text, p_request_id text)
RETURNS TABLE (result_order integer, result_old text, result_new text)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $fn$
#variable_conflict use_column
DECLARE
  v_old text;
BEGIN
  IF p_new IS NULL OR p_new NOT IN ('On Hold', 'Approved', 'Rejected') THEN
    RAISE EXCEPTION 'Status tujuan tidak valid' USING ERRCODE = '22023';
  END IF;

  SELECT o.status INTO v_old FROM orders o WHERE o.order_number = p_order FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Pesanan tidak ditemukan' USING ERRCODE = 'P0002';
  END IF;

  IF NOT ((v_old = 'On Hold' AND p_new IN ('Approved', 'Rejected'))
       OR (v_old IN ('Approved', 'Rejected') AND p_new = 'On Hold')) THEN
    RAISE EXCEPTION 'Status % tidak dapat diubah menjadi %', v_old, p_new USING ERRCODE = 'AX001';
  END IF;

  UPDATE orders SET status = p_new WHERE order_number = p_order;
  INSERT INTO ops.order_status_log (order_number, old_status, new_status, note, request_id)
  VALUES (p_order, v_old, p_new, left(NULLIF(trim(p_note), ''), 200), left(p_request_id, 64));

  RETURN QUERY SELECT p_order, v_old, p_new;
END
$fn$;

REVOKE ALL ON FUNCTION public.change_order_status(integer, text, text, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.change_order_status(integer, text, text, text) TO :"ops_user";
GRANT CONNECT ON DATABASE :"db_name" TO :"ops_user";
GRANT USAGE ON SCHEMA public TO :"ops_user";

-- ---------- view riwayat untuk dashboard (aplikasi hanya membaca view, bukan tabel audit) ----------
CREATE OR REPLACE VIEW public.v_order_status_log AS
SELECT l.id, l.order_number, c.customer_name, l.old_status, l.new_status, l.note,
       to_char(l.changed_at AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"') AS changed_at,
       (l.new_status <> 'On Hold'
        AND o.status = l.new_status
        AND l.id = (SELECT max(x.id) FROM ops.order_status_log x WHERE x.order_number = l.order_number)) AS can_revert
FROM ops.order_status_log l
JOIN public.orders o    ON o.order_number = l.order_number
JOIN public.customers c ON c.customer_number = o.customer_number
ORDER BY l.id DESC
LIMIT 15;

GRANT SELECT ON public.v_order_status_log TO :"app_user";
EOSQL
