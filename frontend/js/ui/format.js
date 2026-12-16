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

// ISO UTC ("2026-11-17T09:04:47Z") -> jam lokal "09.04"
export function fmtClock(iso) {
  return new Date(iso).toLocaleTimeString('id-ID', { hour: '2-digit', minute: '2-digit' });
}
// ISO UTC -> "17 Nov 2026 09.04"
export function fmtDateTime(iso) {
  const d = new Date(iso);
  return `${d.getDate()} ${MONTHS[d.getMonth()]} ${d.getFullYear()} ${fmtClock(iso)}`;
}

// Label status pesanan dalam bahasa Indonesia (nilai di database tetap bahasa Inggris)
export const STATUS_LABEL = {
  'On Hold': 'Ditahan',
  Approved: 'Disetujui',
  Rejected: 'Ditolak',
  Shipped: 'Terkirim',
  Resolved: 'Selesai',
  Cancelled: 'Dibatalkan',
  'In Process': 'Diproses',
  Disputed: 'Sengketa',
};
export const fmtStatus = (status) => STATUS_LABEL[status] ?? status;
