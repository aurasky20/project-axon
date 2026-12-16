import { el } from './dom.js';

// Palet: oranye aksen (dari PPT), slate, dan abu baja
export const COLORS = {
  accent: '#e0661a',
  accentSoft: '#f3b48b',
  slate: '#3b4a5a',
  steel: '#a3afbb',
  grid: '#e6e9ed',
  text: '#5f6a75',
  series: ['#e0661a', '#3b4a5a', '#a3afbb', '#f3b48b', '#6d7f92', '#c9d1d9'],
};

const instances = new Map();

// Gambar chart di dalam `root`; chart lama dengan key sama dihancurkan lebih dulu.
export function drawChart(root, key, config, { tall = false, label = '' } = {}) {
  const Chart = window.Chart;
  if (!Chart) throw new Error('Chart.js belum dimuat');
  instances.get(key)?.destroy();

  const canvas = el('canvas', { role: 'img', 'aria-label': label });
  root.append(el('div', { class: tall ? 'chart tall' : 'chart' }, canvas));

  const defaults = {
    responsive: true,
    maintainAspectRatio: false,
    font: { family: getComputedStyle(document.body).fontFamily },
    color: COLORS.text,
  };
  const chart = new Chart(canvas, { ...config, options: { ...defaults, ...config.options } });
  instances.set(key, chart);
  return chart;
}

export const gridScale = (extra = {}) => ({
  grid: { color: COLORS.grid }, border: { display: false }, ticks: { color: COLORS.text }, ...extra,
});
export const plainScale = (extra = {}) => ({
  grid: { display: false }, border: { color: COLORS.grid }, ticks: { color: COLORS.text }, ...extra,
});

// Dipanggil setelah halaman ditampilkan agar chart menyesuaikan ukuran kontainernya
export function resizeCharts() {
  for (const chart of instances.values()) chart.resize();
}
