import { table, miniBar, empty } from '../ui/dom.js';
import { fmtNumber, fmtDate } from '../ui/format.js';

export default {
  id: 'slowest-shipping',
  endpoints: { orders: '/api/slowest-shipping' },
  render(root, { orders }) {
    if (!orders.length) return empty(root, 'Belum ada pesanan yang dikirim.');
    const max = Math.max(...orders.map((o) => o.days_to_ship));
    root.append(table([
      { label: 'Pelanggan', render: (r) => r.customer_name },
      { label: 'Dipesan', render: (r) => fmtDate(r.order_date) },
      { label: 'Dikirim', render: (r) => fmtDate(r.shipped_date) },
      { label: 'Hari', align: 'num', render: (r) => fmtNumber(r.days_to_ship) },
      { label: '', render: (r) => miniBar(r.days_to_ship, max) },
    ], orders));
  },
};
