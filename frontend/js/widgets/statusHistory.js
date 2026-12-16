import { el, table, empty } from '../ui/dom.js';
import { fmtDateTime, fmtStatus } from '../ui/format.js';
import { statusTag } from '../ui/statusTag.js';
import { askConfirm } from '../ui/actionForm.js';
import { toast } from '../ui/toast.js';
import { postJSON } from '../api.js';

function revertCell(row) {
  const cell = el('div', { class: 'actions' });
  if (!row.can_revert) return cell;
  const button = el('button', { type: 'button', class: 'btn btn-sm', text: 'Kembalikan ke Ditahan' });
  button.addEventListener('click', () => askConfirm(cell, {
    question: `Kembalikan pesanan #${row.order_number} ke ${fmtStatus('On Hold')}?`,
    confirmLabel: 'Ya, kembalikan',
    onConfirm: async (note) => {
      await postJSON(`/api/orders/${row.order_number}/status`, { status: 'On Hold', note });
      toast(`Pesanan #${row.order_number} dikembalikan ke ${fmtStatus('On Hold')}.`, 'ok');
      document.dispatchEvent(new CustomEvent('axon:data-changed'));
    },
  }));
  cell.append(button);
  return cell;
}

export default {
  id: 'status-history',
  endpoints: { history: '/api/status-history' },
  render(root, { history }) {
    if (!history.length) return empty(root, 'Belum ada perubahan status.');
    root.append(table([
      { label: 'Waktu', render: (r) => fmtDateTime(r.changed_at) },
      { label: 'Pesanan', render: (r) => `#${r.order_number}` },
      { label: 'Pelanggan', render: (r) => r.customer_name },
      { label: 'Perubahan', render: (r) => el('span', { class: 'change' }, statusTag(r.old_status), ' → ', statusTag(r.new_status)) },
      { label: 'Catatan', wrap: true, render: (r) => r.note || '-' },
      { label: '', render: (r) => revertCell(r) },
    ], history));
  },
};
