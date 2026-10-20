import { getJSON } from './api.js';
import { widgets } from './widgets/index.js';
import { el } from './ui/dom.js';

const REFRESH_MS = 60 * 1000;
let cycle = new Map(); // satu siklus pemuatan: endpoint yang sama hanya diambil sekali

function fetchOnce(path, opts) {
  if (!cycle.has(path)) cycle.set(path, getJSON(path, opts));
  return cycle.get(path);
}

function bodyOf(widget) {
  return document.querySelector(`[data-widget="${widget.id}"] .panel-body`);
}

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
    root.replaceChildren(el('p', { class: 'error' },
      'Data tidak dapat dimuat. Periksa koneksi ke API, lalu coba lagi.',
      el('button', { type: 'button', class: 'btn', text: 'Coba lagi', onclick: null })));
    root.querySelector('button').addEventListener('click', () => { cycle = new Map(); loadWidget(widget); });
    widget.onError?.(err);
  }
}

async function refreshAll() {
  cycle = new Map();
  await Promise.all(widgets.map(loadWidget));
  const stamp = new Date().toLocaleTimeString('id-ID');
  document.getElementById('updated-at').textContent = `Diperbarui ${stamp}`;
}

let timer = null;
function applyAutoRefresh() {
  clearInterval(timer);
  if (document.getElementById('auto-refresh').checked) timer = setInterval(refreshAll, REFRESH_MS);
}

document.getElementById('refresh-btn').addEventListener('click', refreshAll);
document.getElementById('auto-refresh').addEventListener('change', applyAutoRefresh);
applyAutoRefresh();
refreshAll();
