import { el, table, empty } from '../ui/dom.js';
import { drawChart, COLORS, gridScale, plainScale } from '../ui/chartKit.js';
import { fmtNumber, fmtClock, fmtDateTime } from '../ui/format.js';

// Bab 6: ringkasan log terpusat (Fluent Bit -> PostgreSQL). Data berasal dari view agregat.
export default {
  id: 'log-pipeline',
  endpoints: {
    services: '/api/log-services',
    perMinute: '/api/log-per-minute',
    issues: '/api/log-issues',
  },
  render(root, { services, perMinute, issues }) {
    if (!services.length) {
      return empty(root, 'Belum ada log tercatat. Pastikan container fluent-bit berjalan, lalu muat ulang beberapa saat lagi.');
    }

    const left = el('div', {},
      el('h4', { text: 'Log menurut layanan' }),
      table([
        { label: 'Layanan', render: (r) => r.service },
        { label: 'Total', align: 'num', render: (r) => fmtNumber(r.total_events) },
        { label: '1 jam', align: 'num', render: (r) => fmtNumber(r.last_hour) },
        { label: 'Error', align: 'num', render: (r) => (r.error_events > 0 ? el('span', { class: 'tag', text: fmtNumber(r.error_events) }) : '0') },
        { label: 'Terakhir', render: (r) => fmtDateTime(r.last_event) },
      ], services));

    const right = el('div', {}, el('h4', { text: 'Event log per menit (10 menit terakhir)' }));
    if (perMinute.length) {
      drawChart(right, `${this.id}-minute`, {
        type: 'bar',
        data: {
          labels: perMinute.map((m) => fmtClock(m.minute)),
          datasets: [{ label: 'Event', data: perMinute.map((m) => m.total_events), backgroundColor: COLORS.slate, borderRadius: 3 }],
        },
        options: {
          plugins: { legend: { display: false } },
          scales: { x: plainScale(), y: gridScale({ beginAtZero: true }) },
        },
      }, { label: 'Diagram batang jumlah event log per menit' });
    } else {
      right.append(el('p', { class: 'empty', text: 'Tidak ada event dalam 10 menit terakhir.' }));
    }

    root.append(el('div', { class: 'cols' }, left, right));

    root.append(el('h4', { class: 'sub', text: 'Peringatan dan error terbaru' }));
    if (!issues.length) {
      root.append(el('p', { class: 'empty', text: 'Tidak ada peringatan atau error pada log.' }));
    } else {
      root.append(table([
        { label: 'Waktu', render: (r) => fmtDateTime(r.time) },
        { label: 'Layanan', render: (r) => r.service },
        { label: 'Level', render: (r) => el('span', { class: 'tag', text: r.level }) },
        { label: 'Pesan', wrap: true, render: (r) => r.message },
      ], issues));
    }
  },
};
