import { drawChart, COLORS, gridScale, plainScale } from '../ui/chartKit.js';
import { MONTHS } from '../ui/format.js';

export default {
  id: 'monthly-orders',
  endpoints: { months: '/api/orders-by-month' },
  render(root, { months }) {
    const years = [...new Set(months.map((m) => m.year))];
    const datasets = years.map((year, i) => ({
      label: String(year),
      data: MONTHS.map((_, idx) => months.find((m) => m.year === year && m.month === idx + 1)?.total_orders ?? null),
      borderColor: COLORS.series[i % COLORS.series.length],
      backgroundColor: COLORS.series[i % COLORS.series.length],
      tension: 0.25,
      pointRadius: 3,
      spanGaps: false,
    }));
    drawChart(root, this.id, {
      type: 'line',
      data: { labels: MONTHS, datasets },
      options: {
        interaction: { mode: 'index', intersect: false },
        plugins: { legend: { position: 'bottom', labels: { boxWidth: 12 } } },
        scales: { x: plainScale(), y: gridScale({ beginAtZero: true }) },
      },
    }, { label: 'Diagram garis jumlah pesanan per bulan untuk setiap tahun' });
  },
};
