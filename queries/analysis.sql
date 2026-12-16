-- Query analisis log terpusat (jalankan: ./scripts/query-logs.sh)
\pset pager off
\timing on

-- 1. Jumlah event dan rentang waktu
SELECT count(*) AS total_event, min(time) AS event_pertama, max(time) AS event_terakhir
FROM logs.fluentbit;

-- 2. Distribusi per tag (sumber log)
SELECT tag, count(*) AS total FROM logs.fluentbit GROUP BY tag ORDER BY total DESC, tag;

-- 3. Event terbaru (view recent_logs)
TABLE logs.recent_logs LIMIT 15;

-- 4. Peristiwa error / server error (field hasil parsing JSON)
SELECT time, tag,
       coalesce(data ->> 'msg', data ->> 'event', concat_ws(' ', data ->> 'method', data ->> 'path', data ->> 'status')) AS pesan
FROM logs.fluentbit
WHERE lower(coalesce(data ->> 'level', data ->> 'severity', '')) IN ('error', 'critical')
   OR (data ->> 'status') ~ '^5'
ORDER BY time DESC
LIMIT 20;

-- 5. Jumlah log per menit, 10 menit terakhir (laju ingest)
SELECT date_trunc('minute', time) AS menit, count(*) AS total
FROM logs.fluentbit
WHERE time > now() - interval '10 minutes'
GROUP BY 1 ORDER BY 1 DESC;

-- 6. Telusuri satu request lintas Nginx dan API (ganti nilai request_id)
-- SELECT time, tag, data ->> 'method' AS method, data ->> 'path' AS path, data ->> 'status' AS status
-- FROM logs.fluentbit WHERE data ->> 'request_id' = 'GANTI-DENGAN-REQUEST-ID' ORDER BY time;

-- 7. Record yang gagal di-parse (bukan JSON) dihitung agar penurunan kualitas data terlihat
SELECT tag, count(*) AS tanpa_struktur
FROM logs.fluentbit
WHERE NOT (data ? 'level') AND NOT (data ? 'severity')
GROUP BY tag ORDER BY tanpa_struktur DESC;

-- 8. Tipe data kolom data harus jsonb
SELECT pg_typeof(data) AS tipe, count(*) FROM logs.fluentbit GROUP BY 1;
