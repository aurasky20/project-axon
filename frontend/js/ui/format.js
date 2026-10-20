const nf = new Intl.NumberFormat('id-ID');
const usd = new Intl.NumberFormat('id-ID', { style: 'currency', currency: 'USD', maximumFractionDigits: 0 });
const usdCompact = new Intl.NumberFormat('id-ID', { style: 'currency', currency: 'USD', notation: 'compact', maximumFractionDigits: 2 });

export const MONTHS = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];

export const fmtNumber = (n) => nf.format(n);
export const fmtUSD = (n) => usd.format(n);
export const fmtUSDCompact = (n) => usdCompact.format(n);

// "2004-11-19" -> "19 Nov 2004"
export function fmtDate(iso) {
  if (!iso) return '-';
  const [y, m, d] = iso.split('-').map(Number);
  return `${d} ${MONTHS[m - 1]} ${y}`;
}

export function fmtDuration(seconds) {
  const d = Math.floor(seconds / 86400);
  const h = Math.floor((seconds % 86400) / 3600);
  const m = Math.floor((seconds % 3600) / 60);
  if (d > 0) return `${d} h ${h} j`;
  if (h > 0) return `${h} j ${m} m`;
  if (m > 0) return `${m} m ${seconds % 60} d`;
  return `${seconds} d`;
}
