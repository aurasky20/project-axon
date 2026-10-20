// Pembungkus fetch untuk API dashboard (hanya GET, same-origin).
export async function getJSON(path, { tolerate = [] } = {}) {
  const res = await fetch(path, { headers: { Accept: 'application/json' }, cache: 'no-store' });
  if (!res.ok && !tolerate.includes(res.status)) {
    throw new Error(`Permintaan ${path} gagal (${res.status})`);
  }
  const body = await res.json();
  return body.data;
}
