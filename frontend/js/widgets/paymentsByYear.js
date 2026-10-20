import { drawChart, COLORS, gridScale, plainScale } from '../ui/chartKit.js';
import { fmtUSD, fmtUSDCompact } from '../ui/format.js';

export default {
  id: 'payments-by-year',
  endpoints: { years: '/api/payments-by-year' },
  render(root, { years }) {
    drawChart(root, this.id, {
      type: 'bar',
      data: {
        labels: years.map((y) => String(y.year)),
        datasets: [{ label: 'Pembayaran', data: years.map((y) => y.total_amount), backgroundColor: COLORS.slate, borderRadius: 3 }],
      },
      options: {
        plugins: { legend: { display: false }, tooltip: { callbacks: { label: (c) => fmtUSD(c.parsed.y) } } },
        scales: { x: plainScale(), y: gridScale({ beginAtZero: true, ticks: { color: COLORS.text, callback: (v) => fmtUSDCompact(v) } }) },
      },
    }, { label: 'Diagram batang total pembayaran per tahun' });
  },
};
