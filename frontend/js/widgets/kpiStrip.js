import { el } from '../ui/dom.js';
import { fmtNumber, fmtUSDCompact } from '../ui/format.js';

export default {
  id: 'kpi-strip',
  endpoints: { summary: '/api/summary' },
  render(root, { summary: s }) {
    const items = [
      { label: 'Pelanggan', value: fmtNumber(s.total_customers), hint: `${fmtNumber(s.total_employees)} karyawan, ${fmtNumber(s.total_offices)} kantor` },
      { label: 'Pesanan', value: fmtNumber(s.total_orders), hint: `${fmtNumber(s.shipped_orders)} sudah terkirim` },
      { label: 'Produk', value: fmtNumber(s.total_products), hint: `${fmtNumber(s.total_product_lines)} lini, ${fmtNumber(s.total_vendors)} vendor` },
      { label: 'Nilai penjualan', value: fmtUSDCompact(s.total_sales_value), hint: 'Dari seluruh detail pesanan' },
      { label: 'Pembayaran diterima', value: fmtUSDCompact(s.total_payments), hint: `${Math.round((s.total_payments / s.total_sales_value) * 100)}% dari nilai penjualan` },
      { label: 'Pesanan On Hold', value: fmtNumber(s.on_hold_orders), hint: 'Perlu ditindaklanjuti', alert: s.on_hold_orders > 0 },
    ];
    root.append(...items.map((i) => el('div', { class: 'kpi', 'data-alert': i.alert ? 'true' : null },
      el('div', { class: 'kpi-label', text: i.label }),
      el('div', { class: 'kpi-value', text: i.value }),
      el('div', { class: 'kpi-hint', text: i.hint }))));
  },
};
