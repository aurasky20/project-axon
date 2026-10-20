import { table, miniBar, empty } from '../ui/dom.js';
import { fmtNumber } from '../ui/format.js';

export default {
  id: 'sales-reps',
  endpoints: { reps: '/api/sales-reps' },
  render(root, { reps }) {
    if (!reps.length) return empty(root, 'Belum ada data sales representative.');
    const maxOrders = Math.max(...reps.map((r) => r.total_orders));
    root.append(table([
      { label: 'Sales representative', render: (r) => r.rep_name },
      { label: 'Kantor', render: (r) => r.office_city },
      { label: 'Pelanggan', align: 'num', render: (r) => fmtNumber(r.total_customers) },
      { label: 'Pesanan', align: 'num', render: (r) => fmtNumber(r.total_orders) },
      { label: '', render: (r) => miniBar(r.total_orders, maxOrders) },
    ], reps));
  },
};
