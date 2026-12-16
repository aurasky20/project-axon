import { el } from './dom.js';
import { fmtStatus } from './format.js';

const TONE = { Approved: 'ok', Rejected: 'bad', 'On Hold': 'warn' };

// Label status berwarna: Disetujui (hijau), Ditolak (merah), Ditahan (oranye)
export function statusTag(status) {
  return el('span', { class: 'tag', 'data-tone': TONE[status] || null, text: fmtStatus(status) });
}
