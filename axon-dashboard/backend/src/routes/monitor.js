'use strict';
const express = require('express');
const { pool, query, ping } = require('../db');

const router = express.Router();
const startedAt = new Date();

// Dipakai healthcheck Docker dan monitoring eksternal
router.get('/health', async (req, res) => {
  try {
    const latencyMs = await ping();
    res.json({ status: 'ok', db: 'up', latencyMs: Math.round(latencyMs * 10) / 10 });
  } catch (err) {
    res.status(503).json({ status: 'degraded', db: 'down' });
  }
});

// Data untuk panel "Status sistem" di dashboard
router.get('/monitor', async (req, res, next) => {
  const api = {
    startedAt: startedAt.toISOString(),
    uptimeSeconds: Math.round(process.uptime()),
    memoryMb: Math.round(process.memoryUsage().rss / 1048576),
  };
  const dbPool = { total: pool.totalCount, idle: pool.idleCount, waiting: pool.waitingCount };
  try {
    const latencyMs = await ping();
    const { rows } = await query('SELECT table_name, total_rows FROM v_table_rowcounts ORDER BY table_name');
    res.json({
      data: {
        api,
        db: { status: 'up', latencyMs: Math.round(latencyMs * 10) / 10, pool: dbPool },
        tables: rows,
        checkedAt: new Date().toISOString(),
      },
    });
  } catch (err) {
    res.status(503).json({
      data: { api, db: { status: 'down', latencyMs: null, pool: dbPool }, tables: [], checkedAt: new Date().toISOString() },
    });
  }
});

module.exports = router;
