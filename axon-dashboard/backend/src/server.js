'use strict';
const express = require('express');
const helmet = require('helmet');
const rateLimit = require('express-rate-limit');
const { pool } = require('./db');
const monitorRoutes = require('./routes/monitor');
const dashboardRoutes = require('./routes/dashboard');

const app = express();
app.disable('x-powered-by');
app.set('trust proxy', 1); // satu hop: Nginx reverse proxy
app.use(helmet());
app.use(rateLimit({ windowMs: 60 * 1000, limit: 120, standardHeaders: true, legacyHeaders: false }));

// Log akses satu baris JSON ke stdout (mudah dikumpulkan oleh logging terpusat)
app.use((req, res, next) => {
  const t0 = Date.now();
  res.on('finish', () => {
    console.log(JSON.stringify({
      level: 'info', method: req.method, path: req.originalUrl.split('?')[0], status: res.statusCode, ms: Date.now() - t0,
    }));
  });
  next();
});

// API hanya membaca data
app.use('/api', (req, res, next) => {
  if (req.method !== 'GET' && req.method !== 'HEAD') {
    return res.status(405).json({ error: 'Metode tidak diizinkan' });
  }
  res.set('Cache-Control', 'no-store');
  next();
});
app.use('/api', monitorRoutes);
app.use('/api', dashboardRoutes);
app.use('/api', (req, res) => res.status(404).json({ error: 'Endpoint tidak ditemukan' }));

// eslint-disable-next-line no-unused-vars
app.use((err, req, res, next) => {
  console.error(JSON.stringify({ level: 'error', msg: err.message, path: req.path }));
  res.status(500).json({ error: 'Terjadi kesalahan pada server' });
});

const port = Number(process.env.PORT || 3000);
const server = app.listen(port, '0.0.0.0', () => {
  console.log(JSON.stringify({ level: 'info', msg: `API berjalan di port ${port}` }));
});

function shutdown(signal) {
  console.log(JSON.stringify({ level: 'info', msg: `${signal} diterima, menutup server` }));
  server.close(() => pool.end().then(() => process.exit(0)));
  setTimeout(() => process.exit(1), 8000).unref();
}
process.on('SIGTERM', () => shutdown('SIGTERM'));
process.on('SIGINT', () => shutdown('SIGINT'));
