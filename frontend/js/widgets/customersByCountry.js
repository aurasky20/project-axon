import { drawChart, COLORS, gridScale, plainScale } from '../ui/chartKit.js';
import { fmtNumber } from '../ui/format.js';

export default {
  id: 'customers-by-country',
  endpoints: { countries: '/api/customers-by-country' },
  render(root, { countries }) {
    const top = countries.slice(0, 5);
    drawChart(root, this.id, {
      type: 'bar',
      data: {
        labels: top.map((c) => c.country),
        datasets: [{
          label: 'Pelanggan',
          data: top.map((c) => c.total_customers),
          backgroundColor: top.map((_, i) => (i === 0 ? COLORS.accent : COLORS.steel)),
          borderRadius: 3,
        }],
      },
      options: {
        plugins: { legend: { display: false }, tooltip: { callbacks: { label: (c) => `${fmtNumber(c.parsed.y)} pelanggan` } } },
        scales: { x: plainScale(), y: gridScale({ beginAtZero: true }) },
      },
    }, { label: 'Diagram batang 5 negara dengan pelanggan terbanyak' });
  },
};
