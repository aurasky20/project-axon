import { drawChart, COLORS, gridScale, plainScale } from '../ui/chartKit.js';
import { fmtNumber } from '../ui/format.js';

export default {
  id: 'product-lines',
  endpoints: { lines: '/api/product-lines' },
  render(root, { lines }) {
    drawChart(root, this.id, {
      type: 'bar',
      data: {
        labels: lines.map((l) => l.product_line),
        datasets: [{
          label: 'Unit dipesan',
          data: lines.map((l) => l.total_ordered),
          backgroundColor: lines.map((_, i) => (i < 2 ? COLORS.accent : COLORS.steel)),
          borderRadius: 3,
        }],
      },
      options: {
        indexAxis: 'y',
        plugins: { legend: { display: false }, tooltip: { callbacks: { label: (c) => `${fmtNumber(c.parsed.x)} unit` } } },
        scales: { x: gridScale({ beginAtZero: true }), y: plainScale() },
      },
    }, { tall: true, label: 'Diagram batang kuantitas pesanan per lini produk' });
  },
};
