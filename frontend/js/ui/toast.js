// Notifikasi singkat (aria-live) untuk hasil aksi.
let timer = null;

export function toast(message, tone = 'ok') {
  const node = document.getElementById('toast');
  if (!node) return;
  node.textContent = message;
  node.dataset.tone = tone;
  node.hidden = false;
  clearTimeout(timer);
  timer = setTimeout(() => { node.hidden = true; }, 6000);
}
