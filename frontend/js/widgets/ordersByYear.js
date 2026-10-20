import { drawChart, COLORS, gridScale, plainScale } from '../ui/chartKit.js';
import { fmtNumber } from '../ui/format.js';

export default {
  id: 'orders-by-year',
  endpoints: { years: '/api/orders-by-year' },
  render(root, { years }) {
    const peak = Math.max(...years.map((y) => y.total_orders));
    drawChart(root, this.id, {
      type: 'bar',
      data: {
        labels: years.map((y) => String(y.year)),
        datasets: [{
          label: 'Pesanan',
          data: years.map((y) => y.total_orders),
          backgroundColor: years.map((y) => (y.total_orders === peak ? COLORS.accent : COLORS.steel)),
          borderRadius: 3,
        }],
      },
      options: {
        plugins: { legend: { display: false }, tooltip: { callbacks: { label: (c) => `${fmtNumber(c.parsed.y)} pesanan` } } },
        scales: { x: plainScale(), y: gridScale({ beginAtZero: true }) },
      },
    }, { label: 'Diagram batang jumlah pesanan per tahun' });
  },
};
