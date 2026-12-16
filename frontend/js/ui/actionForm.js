import { el } from './dom.js';

/**
 * Konfirmasi inline sebelum aksi yang mengubah data (tanpa dialog bawaan browser).
 * Mengganti isi `container` dengan pertanyaan + catatan opsional + tombol Konfirmasi/Batal.
 * onConfirm(note) harus mengembalikan Promise; bila menolak, pesan galat ditampilkan di tempat.
 */
export function askConfirm(container, { question, confirmLabel, tone = 'ok', onConfirm }) {
  const original = [...container.childNodes];
  const restore = () => container.replaceChildren(...original);

  const note = el('input', { type: 'text', maxlength: '200', placeholder: 'Catatan (opsional)', 'aria-label': 'Catatan keputusan', class: 'note-input' });
  const confirm = el('button', { type: 'button', class: `btn btn-sm ${tone === 'bad' ? 'btn-bad' : 'btn-ok'}`, text: confirmLabel });
  const cancel = el('button', { type: 'button', class: 'btn btn-sm', text: 'Batal' });
  const error = el('span', { class: 'inline-error', role: 'alert' });

  cancel.addEventListener('click', restore);
  confirm.addEventListener('click', async () => {
    confirm.disabled = true; cancel.disabled = true; error.textContent = '';
    try {
      await onConfirm(note.value.trim());
    } catch (err) {
      error.textContent = err.message;
      confirm.disabled = false; cancel.disabled = false;
    }
  });

  container.replaceChildren(el('div', { class: 'confirm' }, el('span', { class: 'confirm-q', text: question }), note, confirm, cancel, error));
  note.focus();
}
