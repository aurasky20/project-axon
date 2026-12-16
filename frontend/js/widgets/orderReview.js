import { el, table, empty } from '../ui/dom.js';
import { fmtNumber, fmtUSD, fmtDate } from '../ui/format.js';
import { statusTag } from '../ui/statusTag.js';
import { askConfirm } from '../ui/actionForm.js';
import { toast } from '../ui/toast.js';
import { postJSON } from '../api.js';

const DECISIONS = {
  Approved: { button: 'Setujui', tone: 'ok', question: (n) => `Setujui pesanan #${n}?`, confirm: 'Ya, setujui', done: (n) => `Pesanan #${n} disetujui.` },
  Rejected: { button: 'Tolak', tone: 'bad', question: (n) => `Tolak pesanan #${n}?`, confirm: 'Ya, tolak', done: (n) => `Pesanan #${n} ditolak.` },
};

function actionCell(order) {
  const cell = el('div', { class: 'actions' });
  for (const [status, d] of Object.entries(DECISIONS)) {
    const button = el('button', { type: 'button', class: `btn btn-sm ${d.tone === 'bad' ? 'btn-bad' : 'btn-ok'}`, text: d.button });
    button.addEventListener('click', () => askConfirm(cell, {
      question: d.question(order.order_number),
      confirmLabel: d.confirm,
      tone: d.tone,
      onConfirm: async (note) => {
        await postJSON(`/api/orders/${order.order_number}/status`, { status, note });
        toast(d.done(order.order_number), d.tone);
        document.dispatchEvent(new CustomEvent('axon:data-changed'));
      },
    }));
    cell.append(button);
  }
  return cell;
}

export default {
  id: 'order-review',
  endpoints: { orders: '/api/on-hold-orders' },
  render(root, { orders }) {
    if (!orders.length) return empty(root, 'Tidak ada pesanan yang menunggu verifikasi.');
    root.append(table([
      { label: 'Pesanan', render: (r) => `#${r.order_number}` },
      { label: 'Pelanggan', render: (r) => r.customer_name },
      { label: 'Tanggal', render: (r) => fmtDate(r.order_date) },
      { label: 'Produk', align: 'num', render: (r) => fmtNumber(r.total_products) },
      { label: 'Nilai', align: 'num', render: (r) => fmtUSD(r.total_price) },
      { label: 'Status', render: (r) => statusTag(r.status) },
      { label: 'Keputusan', render: (r) => actionCell(r) },
    ], orders));
  },
};
