import { el, table } from '../ui/dom.js';
import { fmtNumber, fmtDuration } from '../ui/format.js';

const chip = () => document.getElementById('status-chip');

function setChip(state, text) {
  const node = chip();
  if (!node) return;
  node.dataset.state = state;
  node.textContent = text;
}

const row = (k, v) => [el('dt', { text: k }), el('dd', { text: v })];
const tag = (up) => el('span', { class: 'tag', text: up ? 'Aktif' : 'Mati' });

export default {
  id: 'system-status',
  endpoints: { monitor: '/api/monitor' },
  tolerate: [503], // saat DB mati API tetap membalas 503 dengan data status
  render(root, { monitor: m }) {
    const dbUp = m.db.status === 'up';
    setChip(dbUp ? 'ok' : 'bad', dbUp ? 'Sistem normal' : 'Database tidak dapat dihubungi');

    root.append(
      el('div', { class: 'status-tiles' },
        el('div', { class: 'tile' }, el('h4', {}, 'API', tag(true)),
          el('dl', {}, ...row('Waktu aktif', fmtDuration(m.api.uptimeSeconds)), ...row('Memori', `${m.api.memoryMb} MB`))),
        el('div', { class: 'tile' }, el('h4', {}, 'Database', tag(dbUp)),
          el('dl', {},
            ...row('Latensi', m.db.latencyMs === null ? '-' : `${m.db.latencyMs} ms`),
            ...row('Koneksi', `${m.db.pool.total} total, ${m.db.pool.idle} idle, ${m.db.pool.waiting} antre`)))),
      m.tables.length
        ? table([
          { label: 'Tabel', render: (r) => r.table_name },
          { label: 'Jumlah baris', align: 'num', render: (r) => fmtNumber(r.total_rows) },
        ], m.tables)
        : el('p', { class: 'empty', text: 'Jumlah baris tidak tersedia karena database tidak merespons.' }));
  },
  onError() {
    setChip('bad', 'API tidak dapat dihubungi');
  },
};
