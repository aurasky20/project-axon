'use strict';
const express = require('express');
const helmet = require('helmet');
const rateLimit = require('express-rate-limit');
const { randomUUID } = require('crypto');
const { pool } = require('./db');
const { log } = require('./logger');
const monitorRoutes = require('./routes/monitor');
const dashboardRoutes = require('./routes/dashboard');
const operationsRoutes = require('./routes/operations');

const app = express();
app.disable('x-powered-by');
app.set('trust proxy', 1); // satu hop: Nginx reverse proxy
app.use(helmet());
app.use(rateLimit({ windowMs: 60 * 1000, limit: 120, standardHeaders: true, legacyHeaders: false }));

// Correlation ID: dibuat Nginx di batas kepercayaan; nilai tak valid diganti ID baru
app.use((req, res, next) => {
  const incoming = req.get('X-Request-ID') || '';
  req.id = /^[A-Za-z0-9-]{8,64}$/.test(incoming) ? incoming : randomUUID();
  res.set('X-Request-ID', req.id);
  next();
});

// Log akses satu baris JSON ke stdout (dikumpulkan Fluent Bit -> PostgreSQL, Bab 6).
// Hanya metode, path (tanpa query string), status, durasi, dan request_id; tidak ada header/body/secret.
app.use((req, res, next) => {
  const t0 = Date.now();
  res.on('finish', () => {
    const path = req.originalUrl.split('?')[0];
    if (path === '/api/health' && res.statusCode === 200) return; // healthcheck Docker tiap 15 detik
    log(res.statusCode >= 500 ? 'error' : res.statusCode >= 400 ? 'warn' : 'info', {
      request_id: req.id, method: req.method, path, status: res.statusCode, ms: Date.now() - t0,
    });
  });
  next();
});

// API hanya membaca data, kecuali satu endpoint tulis terbatas: POST /api/orders/:n/status
const WRITE_ROUTE = /^\/orders\/\d+\/status$/;
app.use('/api', (req, res, next) => {
  const readOnly = req.method === 'GET' || req.method === 'HEAD';
  const allowedWrite = req.method === 'POST' && WRITE_ROUTE.test(req.path);
  if (!readOnly && !allowedWrite) {
    return res.status(405).json({ error: 'Metode tidak diizinkan' });
  }
  res.set('Cache-Control', 'no-store');
  next();
});
app.use('/api', monitorRoutes);
app.use('/api', dashboardRoutes);
app.use('/api', operationsRoutes);
app.use('/api', (req, res) => res.status(404).json({ error: 'Endpoint tidak ditemukan' }));

// eslint-disable-next-line no-unused-vars
app.use((err, req, res, next) => {
  if (err.status && err.status >= 400 && err.status < 500) { // mis. JSON rusak / body terlalu besar
    return res.status(err.status).json({ error: 'Permintaan tidak valid' });
  }
  log('error', { request_id: req.id, msg: err.message, path: req.originalUrl.split('?')[0] });
  res.status(500).json({ error: 'Terjadi kesalahan pada server' });
});

const port = Number(process.env.PORT || 3000);
const server = app.listen(port, '0.0.0.0', () => {
  log('info', { msg: `API berjalan di port ${port}` });
});

function shutdown(signal) {
  log('info', { msg: `${signal} diterima, menutup server` });
  server.close(() => pool.end().then(() => process.exit(0)));
  setTimeout(() => process.exit(1), 8000).unref();
}
process.on('SIGTERM', () => shutdown('SIGTERM'));
process.on('SIGINT', () => shutdown('SIGINT'));
