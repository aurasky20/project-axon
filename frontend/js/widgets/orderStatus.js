import { drawChart, COLORS } from '../ui/chartKit.js';
import { fmtNumber, fmtStatus } from '../ui/format.js';

export default {
  id: 'order-status',
  endpoints: { status: '/api/order-status' },
  render(root, { status }) {
    drawChart(root, this.id, {
      type: 'doughnut',
      data: {
        labels: status.map((s) => fmtStatus(s.status)),
        datasets: [{ data: status.map((s) => s.total_orders), backgroundColor: COLORS.series, borderWidth: 1, borderColor: '#fff' }],
      },
      options: {
        cutout: '60%',
        plugins: {
          legend: { position: 'right', labels: { boxWidth: 12 } },
          tooltip: { callbacks: { label: (c) => `${c.label}: ${fmtNumber(c.parsed)} pesanan` } },
        },
      },
    }, { label: 'Diagram donat jumlah pesanan menurut status' });
  },
};
