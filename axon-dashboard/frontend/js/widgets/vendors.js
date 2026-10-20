import { table, empty } from '../ui/dom.js';
import { fmtNumber, fmtUSD } from '../ui/format.js';

export default {
  id: 'vendors',
  endpoints: { vendors: '/api/vendors' },
  render(root, { vendors }) {
    if (!vendors.length) return empty(root, 'Belum ada data vendor.');
    root.append(table([
      { label: 'Vendor', render: (r) => r.product_vendor },
      { label: 'Produk dipesan', align: 'num', render: (r) => fmtNumber(r.total_products) },
      { label: 'Kuantitas', align: 'num', render: (r) => fmtNumber(r.total_quantity) },
      { label: 'Nilai penjualan', align: 'num', render: (r) => fmtUSD(r.total_sales) },
      { label: 'Baris pesanan', align: 'num', render: (r) => fmtNumber(r.total_order_lines) },
    ], vendors));
  },
};
