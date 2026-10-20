import { table, empty } from '../ui/dom.js';
import { fmtNumber } from '../ui/format.js';

export default {
  id: 'unordered-products',
  endpoints: { products: '/api/unordered-products' },
  render(root, { products }) {
    if (!products.length) return empty(root, 'Semua produk pernah dipesan.');
    root.append(table([
      { label: 'Produk', wrap: true, render: (r) => r.product_name },
      { label: 'Lini', render: (r) => r.product_line },
      { label: 'Stok', align: 'num', render: (r) => fmtNumber(r.quantity_in_stock) },
    ], products));
  },
};
