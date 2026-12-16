'use strict';
const express = require('express');
const { query } = require('../db');

// Peta endpoint -> view. Nama view berasal dari konstanta ini (bukan input pengguna).
const ENDPOINTS = {
  'summary': { view: 'v_summary', single: true },
  'top-products': { view: 'v_top_products' },
  'customers-by-country': { view: 'v_customers_by_country' },
  'product-lines': { view: 'v_product_lines' },
  'top-customers': { view: 'v_top_customers' },
  'orders-by-year': { view: 'v_orders_by_year' },
  'orders-by-month': { view: 'v_orders_by_month' },
  'payments-by-year': { view: 'v_payments_by_year' },
  'unordered-products': { view: 'v_unordered_products' },
  'sales-reps': { view: 'v_sales_reps' },
  'vendors': { view: 'v_vendors' },
  'on-hold-orders': { view: 'v_on_hold_orders' },
  'slowest-shipping': { view: 'v_slowest_shipping' },
  'status-history': { view: 'v_order_status_log' },
  'order-status': { view: 'v_order_status' },
  // Bab 6: ringkasan log terpusat (view agregat; role aplikasi tidak bisa membaca tabel log)
  'log-services': { view: 'v_log_by_service' },
  'log-per-minute': { view: 'v_log_per_minute' },
  'log-issues': { view: 'v_log_issues' },
};

const router = express.Router();

for (const [path, { view, single }] of Object.entries(ENDPOINTS)) {
  router.get(`/${path}`, async (req, res, next) => {
    try {
      const { rows } = await query(`SELECT * FROM ${view}`);
      res.json({ data: single ? rows[0] : rows });
    } catch (err) {
      next(err);
    }
  });
}

module.exports = router;
