import { getJSON } from './api.js';
import { widgets } from './widgets/index.js';
import { el } from './ui/dom.js';
import { setChip } from './ui/statusChip.js';
import { resizeCharts } from './ui/chartKit.js';
import { initRouter } from './router.js';

const REFRESH_MS = 60 * 1000;
let cycle = new Map(); // satu siklus pemuatan: endpoint yang sama hanya diambil sekali
let currentPage = null;

function fetchOnce(path, opts) {
  if (!cycle.has(path)) cycle.set(path, getJSON(path, opts));
  return cycle.get(path);
}

const bodyOf = (widget) => document.querySelector(`[data-widget="${widget.id}"] .panel-body`);
const pageOf = (widget) => document.querySelector(`[data-widget="${widget.id}"]`)?.closest('[data-page]')?.dataset.page;

async function loadWidget(widget) {
  const root = bodyOf(widget);
  if (!root) return;
  try {
    const keys = Object.keys(widget.endpoints);
    const results = await Promise.all(keys.map((k) => fetchOnce(widget.endpoints[k], { tolerate: widget.tolerate })));
    const data = Object.fromEntries(keys.map((k, i) => [k, results[i]]));
    root.replaceChildren();
    root.removeAttribute('aria-busy');
    widget.render(root, data);
  } catch (err) {
    console.error(`[${widget.id}]`, err);
    root.removeAttribute('aria-busy');
    const retry = el('button', { type: 'button', class: 'btn', text: 'Coba lagi' });
    retry.addEventListener('click', () => { cycle = new Map(); loadWidget(widget); });
    root.replaceChildren(el('p', { class: 'error' }, 'Data tidak dapat dimuat. Periksa koneksi ke API, lalu coba lagi.', retry));
  }
}

// Indikator di header selalu diperbarui, di halaman mana pun
async function checkSystem() {
  try {
    const monitor = await fetchOnce('/api/monitor', { tolerate: [503] });
    const up = monitor.db.status === 'up';
    setChip(up ? 'ok' : 'bad', up ? 'Sistem normal' : 'Database tidak dapat dihubungi');
  } catch (err) {
    setChip('bad', 'API tidak dapat dihubungi');
  }
}

// Hanya widget pada halaman yang sedang dibuka yang dimuat
async function refresh() {
  cycle = new Map();
  await Promise.all([checkSystem(), ...widgets.filter((w) => pageOf(w) === currentPage).map(loadWidget)]);
  document.getElementById('updated-at').textContent = `Diperbarui ${new Date().toLocaleTimeString('id-ID')}`;
  resizeCharts();
}

let timer = null;
function applyAutoRefresh() {
  clearInterval(timer);
  if (document.getElementById('auto-refresh').checked) timer = setInterval(refresh, REFRESH_MS);
}

document.getElementById('refresh-btn').addEventListener('click', refresh);
document.getElementById('auto-refresh').addEventListener('change', applyAutoRefresh);
// Setelah aksi yang mengubah data (mis. status pesanan), muat ulang halaman aktif dan indikator
document.addEventListener('axon:data-changed', refresh);

applyAutoRefresh();
initRouter((page) => {
  currentPage = page;
  refresh();
});
