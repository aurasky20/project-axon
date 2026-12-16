// Pembungkus fetch untuk API dashboard (same-origin).
export async function getJSON(path, { tolerate = [] } = {}) {
  const res = await fetch(path, { headers: { Accept: 'application/json' }, cache: 'no-store' });
  if (!res.ok && !tolerate.includes(res.status)) {
    throw new Error(`Permintaan ${path} gagal (${res.status})`);
  }
  const body = await res.json();
  return body.data;
}

// Satu-satunya jalur tulis. Header X-Requested-With wajib (perlindungan CSRF di backend).
export async function postJSON(path, payload) {
  const res = await fetch(path, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', 'X-Requested-With': 'axon-dashboard', Accept: 'application/json' },
    body: JSON.stringify(payload),
    cache: 'no-store',
  });
  let body = null;
  try { body = await res.json(); } catch (e) { body = null; }
  if (!res.ok) {
    throw new Error(body?.error || `Permintaan ditolak server (HTTP ${res.status})`);
  }
  return body.data;
}
