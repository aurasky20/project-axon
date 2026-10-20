// Pembuat elemen aman: semua teks lewat textContent (tidak ada innerHTML).
export function el(tag, attrs = {}, ...children) {
  const node = document.createElement(tag);
  for (const [key, value] of Object.entries(attrs)) {
    if (value === null || value === undefined || value === false) continue;
    if (key === 'class') node.className = value;
    else if (key === 'text') node.textContent = value;
    else if (key === 'style') Object.assign(node.style, value); // CSSOM, aman terhadap CSP
    else node.setAttribute(key, value === true ? '' : value);
  }
  for (const child of children.flat()) {
    if (child === null || child === undefined || child === false) continue;
    node.append(child.nodeType ? child : document.createTextNode(String(child)));
  }
  return node;
}

export function empty(root, message) {
  root.append(el('p', { class: 'empty', text: message }));
}

// columns: [{ label, align: 'num'|undefined, render: (row) => string | Node }]
export function table(columns, rows) {
  const head = el('tr', {}, columns.map((c) => el('th', { class: c.align, scope: 'col', text: c.label })));
  const body = rows.map((row) =>
    el('tr', {}, columns.map((c) => el('td', { class: [c.align, c.wrap && 'wrap'].filter(Boolean).join(' ') || null }, c.render(row)))));
  return el('div', { class: 'table-wrap' }, el('table', {}, el('thead', {}, head), el('tbody', {}, body)));
}

// Batang kecil proporsional di dalam sel tabel
export function miniBar(value, max) {
  const pct = max > 0 ? Math.max(2, Math.round((value / max) * 100)) : 0;
  return el('div', { class: 'bar', 'aria-hidden': 'true' }, el('span', { style: { width: `${pct}%` } }));
}
