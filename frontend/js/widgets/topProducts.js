import { drawChart, COLORS, gridScale, plainScale } from '../ui/chartKit.js';
import { fmtNumber } from '../ui/format.js';

export default {
  id: 'top-products',
  endpoints: { products: '/api/top-products' },
  render(root, { products }) {
    drawChart(root, this.id, {
      type: 'bar',
      data: {
        labels: products.map((p) => p.product_name),
        datasets: [{
          label: 'Unit dipesan',
          data: products.map((p) => p.total_ordered),
          backgroundColor: products.map((_, i) => (i < 2 ? COLORS.accent : COLORS.steel)),
          borderRadius: 3,
        }],
      },
      options: {
        indexAxis: 'y',
        plugins: { legend: { display: false }, tooltip: { callbacks: { label: (c) => `${fmtNumber(c.parsed.x)} unit` } } },
        scales: { x: gridScale({ beginAtZero: true }), y: plainScale() },
      },
    }, { tall: true, label: 'Diagram batang 10 produk dengan kuantitas pesanan terbanyak' });
  },
};
