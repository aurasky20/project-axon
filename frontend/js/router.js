// Navigasi satu halaman: tiap menu menampilkan satu "halaman" dan menyembunyikan yang lain (tanpa scroll ke bawah).
const PAGES = ['ringkasan', 'penjualan', 'produk', 'pelanggan', 'operasional', 'insight', 'sistem'];

export function initRouter(onChange) {
  const links = [...document.querySelectorAll('.nav a[href^="#"]')];
  const pages = [...document.querySelectorAll('[data-page]')];
  let current = null;

  const fromHash = () => {
    const id = location.hash.slice(1);
    return PAGES.includes(id) ? id : PAGES[0];
  };

  function show(id, { focus }) {
    current = id;
    for (const page of pages) page.hidden = page.dataset.page !== id;
    for (const link of links) {
      if (link.getAttribute('href') === `#${id}`) link.setAttribute('aria-current', 'page');
      else link.removeAttribute('aria-current');
    }
    const active = links.find((l) => l.getAttribute('href') === `#${id}`);
    document.title = `${active ? active.textContent : 'Dashboard'} · Axon Classic Cars`;
    window.scrollTo(0, 0);
    if (focus) document.getElementById(`t-${id}`)?.focus({ preventScroll: true });
    onChange(id);
  }

  for (const link of links) {
    link.addEventListener('click', (event) => {
      event.preventDefault();
      const id = link.getAttribute('href').slice(1);
      if (id !== current) history.pushState({ page: id }, '', `#${id}`);
      show(id, { focus: true });
    });
  }
  // Tombol back/forward browser atau hash yang diubah manual
  window.addEventListener('popstate', () => show(fromHash(), { focus: false }));

  const first = fromHash();
  if (location.hash.slice(1) !== first) history.replaceState(null, '', `#${first}`);
  show(first, { focus: false });
}
