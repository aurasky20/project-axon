'use strict';
const express = require('express');
const rateLimit = require('express-rate-limit');
const { opsPool } = require('../db');
const { log } = require('../logger');

const ALLOWED_STATUS = new Set(['On Hold', 'Approved', 'Rejected']);
const router = express.Router();

const writeLimiter = rateLimit({
  windowMs: 60 * 1000,
  limit: 20,
  standardHeaders: true,
  legacyHeaders: false,
  message: { error: 'Terlalu banyak perubahan status. Coba lagi sebentar lagi.' },
});

// Perlindungan CSRF untuk API tanpa sesi/login:
//  1) header kustom wajib (browser tidak dapat mengirimnya lintas-situs tanpa preflight CORS, dan CORS tidak diaktifkan)
//  2) Content-Type harus application/json
//  3) bila ada header Origin, hostname-nya harus sama dengan Host
function guard(req, res, next) {
  if (req.get('X-Requested-With') !== 'axon-dashboard') {
    return res.status(403).json({ error: 'Permintaan ditolak (header keamanan tidak ada)' });
  }
  if (!req.is('application/json')) {
    return res.status(415).json({ error: 'Content-Type harus application/json' });
  }
  const origin = req.get('Origin');
  if (origin) {
    let originHost = '';
    try { originHost = new URL(origin).hostname; } catch (e) { originHost = ''; }
    const host = (req.get('Host') || '').split(':')[0];
    if (!originHost || originHost !== host) {
      return res.status(403).json({ error: 'Permintaan lintas-situs ditolak' });
    }
  }
  return next();
}

const clean = (text) => text.replace(/[\u0000-\u001f\u007f]/g, ' ').trim();

router.post(
  '/orders/:orderNumber/status',
  writeLimiter,
  guard,
  express.json({ limit: '2kb' }),
  async (req, res, next) => {
    if (!opsPool) {
      return res.status(503).json({ error: 'Fitur ubah status belum dikonfigurasi' });
    }
    if (!/^\d{1,9}$/.test(req.params.orderNumber)) {
      return res.status(400).json({ error: 'Nomor pesanan tidak valid' });
    }
    const orderNumber = Number(req.params.orderNumber);

    const body = req.body && typeof req.body === 'object' ? req.body : {};
    if (typeof body.status !== 'string' || !ALLOWED_STATUS.has(body.status)) {
      return res.status(400).json({ error: 'Status tujuan tidak valid' });
    }
    let note = null;
    if (body.note !== undefined && body.note !== null) {
      if (typeof body.note !== 'string' || body.note.length > 200) {
        return res.status(400).json({ error: 'Catatan harus teks maksimal 200 karakter' });
      }
      note = clean(body.note) || null;
    }

    try {
      const { rows } = await opsPool.query(
        'SELECT result_order, result_old, result_new FROM change_order_status($1, $2, $3, $4)',
        [orderNumber, body.status, note, req.id],
      );
      const r = rows[0];
      log('info', {
        event: 'order_status_changed',
        request_id: req.id,
        order_number: r.result_order,
        old_status: r.result_old,
        new_status: r.result_new,
        client_ip: req.ip,
      });
      return res.json({ data: { order_number: r.result_order, old_status: r.result_old, new_status: r.result_new } });
    } catch (err) {
      if (err.code === '22023') return res.status(400).json({ error: 'Status tujuan tidak valid' });
      if (err.code === 'P0002') return res.status(404).json({ error: 'Pesanan tidak ditemukan' });
      if (err.code === 'AX001') {
        log('warn', { event: 'order_status_rejected', request_id: req.id, order_number: orderNumber, reason: 'transisi tidak diizinkan' });
        return res.status(409).json({ error: err.message });
      }
      return next(err);
    }
  },
);

module.exports = router;
