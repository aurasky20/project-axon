import { el } from '../ui/dom.js';
import { fmtNumber } from '../ui/format.js';

// Insight dan rekomendasi disusun dari data langsung, jadi selalu sesuai isi database.
export default {
  id: 'insights',
  endpoints: {
    summary: '/api/summary',
    countries: '/api/customers-by-country',
    lines: '/api/product-lines',
    products: '/api/top-products',
    customers: '/api/top-customers',
    reps: '/api/sales-reps',
    years: '/api/orders-by-year',
    vendors: '/api/vendors',
    unordered: '/api/unordered-products',
    onHold: '/api/on-hold-orders',
  },
  render(root, d) {
    const [c1, c2] = d.countries;
    const [l1, l2] = d.lines;
    const [p1, p2] = d.products;
    const [k1, k2] = d.customers;
    const topRep = [...d.reps].sort((a, b) => b.total_orders - a.total_orders)[0];
    const peakYear = [...d.years].sort((a, b) => b.total_orders - a.total_orders)[0];
    const topVendors = [...d.vendors].sort((a, b) => b.total_order_lines - a.total_order_lines).slice(0, 3);
    const b = (text) => el('b', { text });

    const insights = [
      el('li', {}, b('Sebaran pelanggan: '), `${c1.country} memiliki pelanggan terbanyak (${fmtNumber(c1.total_customers)} dari ${fmtNumber(d.summary.total_customers)}), disusul ${c2.country} (${fmtNumber(c2.total_customers)}).`),
      el('li', {}, b('Lini produk: '), `${l1.product_line} paling sering dipesan (${fmtNumber(l1.total_ordered)} unit), diikuti ${l2.product_line} (${fmtNumber(l2.total_ordered)} unit).`),
      el('li', {}, b('Produk terlaris: '), `${p1.product_name} (${fmtNumber(p1.total_ordered)} unit), lalu ${p2.product_name} (${fmtNumber(p2.total_ordered)} unit).`),
      el('li', {}, b('Pelanggan teratas: '), `${k1.customer_name} (${fmtNumber(k1.total_orders)} pesanan) dan ${k2.customer_name} (${fmtNumber(k2.total_orders)} pesanan).`),
      el('li', {}, b('Karyawan terbaik: '), `${topRep.rep_name} dari kantor ${topRep.office_city} menangani pesanan terbanyak (${fmtNumber(topRep.total_orders)} pesanan).`),
      el('li', {}, b('Tahun puncak: '), `${peakYear.year} dengan ${fmtNumber(peakYear.total_orders)} pesanan.`),
    ];

    const recs = [
      el('li', {}, b('Ekspansi pasar: '), `jadikan ${c2.country} batu loncatan ke pasar Eropa lain, dengan pemasaran dan keterlibatan pelanggan yang disesuaikan untuk audiens Eropa.`),
      el('li', {}, b('Perluas lini produk: '), `manfaatkan popularitas ${l1.product_line} dan ${l2.product_line} dengan model, variasi, atau aksesori baru.`),
      el('li', {}, b('Promosikan produk terlaris: '), `fokuskan pemasaran pada ${p1.product_name} dan ${p2.product_name}, dan pastikan stoknya selalu ada.`),
      el('li', {}, b('Kemitraan vendor: '), `perkuat kerja sama dengan ${topVendors.map((v) => v.product_vendor).join(', ')}.`),
      el('li', {}, b('Pengakuan karyawan: '), 'terapkan program apresiasi dan jalur pengembangan karier untuk menjaga talenta terbaik.'),
      el('li', {}, b('Tindak lanjut operasional: '), (d.onHold.length ? `${fmtNumber(d.onHold.length)} pesanan On Hold perlu segera diverifikasi` : 'tidak ada pesanan On Hold yang tertunda') + (d.unordered.length ? `, dan ${fmtNumber(d.unordered.length)} produk belum pernah dipesan (${d.unordered.map((u) => u.product_name).join(', ')}) perlu ditinjau.` : '.')),
    ];

    root.append(el('div', { class: 'cols' },
      el('div', {}, el('h4', { text: 'Insight' }), el('ul', {}, insights)),
      el('div', {}, el('h4', { text: 'Rekomendasi' }), el('ul', {}, recs))));
  },
};
