# Pengaturan proxy ke backend, dipakai bersama oleh route GET dan route tulis (ubah status).
proxy_pass http://axon_api;
proxy_http_version 1.1;
proxy_set_header Connection "";
proxy_set_header Host $host;
proxy_set_header X-Real-IP $remote_addr;
# Sengaja bukan $proxy_add_x_forwarded_for: nilai dari client tidak dipercaya, backend hanya melihat satu hop
proxy_set_header X-Forwarded-For $remote_addr;
proxy_set_header X-Forwarded-Proto $scheme;
proxy_set_header X-Request-ID $request_id;   # correlation ID dibuat di batas kepercayaan (proxy)
proxy_connect_timeout 3s;
proxy_read_timeout 10s;

# Header keamanan/cache ditetapkan Nginx sekali (security-headers.inc); sembunyikan versi dari backend agar tidak ganda
proxy_hide_header X-Request-ID;
proxy_hide_header Strict-Transport-Security;
proxy_hide_header Content-Security-Policy;
proxy_hide_header X-Frame-Options;
proxy_hide_header X-Content-Type-Options;
proxy_hide_header Referrer-Policy;
proxy_hide_header Cache-Control;

include /etc/nginx/conf.d/security-headers.inc;
add_header Cache-Control "no-store" always;

# Gagal terkendali bila backend mati/lambat
error_page 502 504 = @api_down;
