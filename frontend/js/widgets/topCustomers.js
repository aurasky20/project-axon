import { table, miniBar, empty } from '../ui/dom.js';
import { fmtNumber } from '../ui/format.js';

export default {
  id: 'top-customers',
  endpoints: { customers: '/api/top-customers' },
  render(root, { customers }) {
    if (!customers.length) return empty(root, 'Belum ada data pesanan pelanggan.');
    const max = Math.max(...customers.map((c) => c.total_orders));
    root.append(table([
      { label: 'Pelanggan', render: (r) => r.customer_name },
      { label: 'Negara', render: (r) => r.country },
      { label: 'Pesanan', align: 'num', render: (r) => fmtNumber(r.total_orders) },
      { label: '', render: (r) => miniBar(r.total_orders, max) },
    ], customers));
  },
};
