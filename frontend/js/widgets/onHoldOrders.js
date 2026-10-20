import { table, el, empty } from '../ui/dom.js';
import { fmtNumber, fmtUSD, fmtDate } from '../ui/format.js';

export default {
  id: 'on-hold-orders',
  endpoints: { orders: '/api/on-hold-orders' },
  render(root, { orders }) {
    if (!orders.length) return empty(root, 'Tidak ada pesanan On Hold.');
    root.append(table([
      { label: 'Pesanan', render: (r) => `#${r.order_number}` },
      { label: 'Pelanggan', render: (r) => r.customer_name },
      { label: 'Tanggal', render: (r) => fmtDate(r.order_date) },
      { label: 'Produk', align: 'num', render: (r) => fmtNumber(r.total_products) },
      { label: 'Nilai', align: 'num', render: (r) => fmtUSD(r.total_price) },
      { label: 'Status', render: (r) => el('span', { class: 'tag', text: r.status }) },
    ], orders));
  },
};
