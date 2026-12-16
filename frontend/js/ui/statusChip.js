// Indikator status sistem di header (hijau/merah).
export function setChip(state, text) {
  const node = document.getElementById('status-chip');
  if (!node) return;
  node.dataset.state = state;
  node.textContent = text;
}
