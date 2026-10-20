'use strict';
const fs = require('fs');
const { Pool, types } = require('pg');

// BIGINT -> number, NUMERIC -> number, DATE -> string "YYYY-MM-DD" (hindari geser zona waktu)
types.setTypeParser(20, (v) => parseInt(v, 10));
types.setTypeParser(1700, (v) => parseFloat(v));
types.setTypeParser(1082, (v) => v);

// Baca secret dari file (NAMA_FILE) bila ada, jika tidak dari environment variable.
function readSecret(name) {
  const file = process.env[`${name}_FILE`];
  if (file) return fs.readFileSync(file, 'utf8').trim();
  return process.env[name];
}

const pool = new Pool({
  host: process.env.DB_HOST || 'db',
  port: Number(process.env.DB_PORT || 5432),
  database: process.env.DB_NAME || 'axon',
  user: process.env.DB_USER || 'axon_app',
  password: readSecret('DB_PASSWORD'),
  max: 5,
  idleTimeoutMillis: 30000,
  connectionTimeoutMillis: 3000,
});

pool.on('error', (err) => {
  console.error(JSON.stringify({ level: 'error', msg: 'pool error', detail: err.message }));
});

const query = (text, params) => pool.query(text, params);

// Cek koneksi + ukur latensi (ms)
async function ping() {
  const t0 = process.hrtime.bigint();
  await pool.query('SELECT 1');
  return Number(process.hrtime.bigint() - t0) / 1e6;
}

module.exports = { pool, query, ping };
