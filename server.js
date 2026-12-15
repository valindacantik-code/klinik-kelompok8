const fs = require('fs'), path = require('path');
for (const l of fs.readFileSync(path.join(__dirname, '.env'), 'utf8').split(/\r?\n/)) {
  const i = l.indexOf('='); if (i > 0) process.env[l.slice(0, i)] ??= l.slice(i + 1);
}
const express = require('express'), session = require('express-session');
const mysql = require('mysql2/promise'), bcrypt = require('bcryptjs');
const env = process.env;
const db = mysql.createPool({ host: env.DB_HOST, user: env.DB_USER, password: env.DB_PASS,
  database: env.DB_NAME, connectionLimit: Number(env.DB_POOL), dateStrings: true, allowPublicKeyRetrieval: true });
const app = express();
app.use(express.json());
app.use(session({ secret: env.SESSION_SECRET, resave: false, saveUninitialized: false,
  cookie: { httpOnly: true, sameSite: 'strict' } }));
app.use(express.static(path.join(__dirname, 'public')));

// Semua query memakai parameter (?) sehingga input tidak dibaca sebagai SQL
const q = async (sql, p = [], c = db) => (await c.execute(sql, p))[0];
const bad = m => Object.assign(new Error(m), { status: 400 });
const int = (v, nama) => { const n = Number(v); if (!Number.isInteger(n) || n < 0) throw bad(nama + ' harus angka bulat'); return n; };
const teks = (v, nama, max) => { v = String(v ?? '').trim(); if (!v || v.length > max) throw bad(`${nama} wajib diisi (maks ${max} huruf)`); return v; };
const route = (method, url, roles, fn) => app[method](url, async (req, res) => {
  try {
    const u = req.session.user;
    if (roles && !u) return res.status(401).json({ error: 'Silakan login' });
    if (roles && !roles.includes(u.role)) return res.status(403).json({ error: 'Role kamu tidak punya akses' });
    res.json(await fn(req, u));
  } catch (e) {
    const fk = e.code === 'ER_ROW_IS_REFERENCED_2' ? 'Data masih dipakai, tidak bisa dihapus'
      : e.code === 'ER_NO_REFERENCED_ROW_2' ? 'ID pasien/dokter tidak ditemukan'
      : e.code === 'ER_DUP_ENTRY' ? 'Data sudah ada' : null;
    if (!e.status && !fk) console.error(e);
    res.status(e.status || (fk ? 400 : 500)).json({ error: fk || (e.status ? e.message : 'Kesalahan server') });
  }
});
const audit = (u, aksi, tabel, id, c) =>
  q('INSERT INTO audit_log (pelaku,aksi,tabel,id_data) VALUES (?,?,?,?)', [u.username, aksi, tabel, id], c);
const SEMUA = ['admin', 'operator', 'manajer'], TULIS = ['admin', 'operator'];

route('post', '/api/login', null, async req => {
  const [u] = await q('SELECT * FROM pengguna WHERE username=?', [teks(req.body.username, 'Username', 50)]);
  if (!u || !(await bcrypt.compare(String(req.body.password ?? ''), u.password_hash)))
    throw Object.assign(new Error('Username atau password salah'), { status: 401 });
  req.session.user = { username: u.username, role: u.role };
  return req.session.user;
});
route('post', '/api/logout', SEMUA, async req => { req.session.destroy(() => {}); return { ok: true }; });

// CRUD pasien (no_hp terenkripsi)
const pasienVal = b => {
  if (!['L', 'P'].includes(b.jenis_kelamin)) throw bad('Jenis kelamin harus L atau P');
  if (!/^\d{4}-\d{2}-\d{2}$/.test(b.tanggal_lahir)) throw bad('Format tanggal: YYYY-MM-DD');
  if (b.no_hp && !/^\d{8,15}$/.test(b.no_hp)) throw bad('No HP 8-15 angka');
  return [teks(b.no_rm, 'No RM', 20), teks(b.nama_pasien, 'Nama', 100), b.jenis_kelamin,
    b.tanggal_lahir, teks(b.kota, 'Kota', 50), b.no_hp || null, env.ENC_KEY];
};
route('get', '/api/pasien', SEMUA, async (req, u) => q(
  `SELECT id_pasien,no_rm,nama_pasien,jenis_kelamin,tanggal_lahir,kota,
   IF(?, CAST(AES_DECRYPT(no_hp,?) AS CHAR), '***') no_hp FROM pasien
   WHERE nama_pasien LIKE ? OR no_rm = ? ORDER BY id_pasien DESC LIMIT 20`,
  [u.role === 'manajer' ? 0 : 1, env.ENC_KEY, `%${req.query.cari || ''}%`, String(req.query.cari || '')]));
route('post', '/api/pasien', TULIS, async (req, u) => {
  const r = await q(`INSERT INTO pasien (no_rm,nama_pasien,jenis_kelamin,tanggal_lahir,kota,no_hp)
    VALUES (?,?,?,?,?,AES_ENCRYPT(?,?))`, pasienVal(req.body));
  await audit(u, 'INSERT', 'pasien', r.insertId); return { id: r.insertId };
});
route('put', '/api/pasien/:id', TULIS, async (req, u) => {
  const id = int(req.params.id, 'ID');
  await q(`UPDATE pasien SET no_rm=?,nama_pasien=?,jenis_kelamin=?,tanggal_lahir=?,kota=?,
    no_hp=AES_ENCRYPT(?,?) WHERE id_pasien=?`, [...pasienVal(req.body), id]);
  await audit(u, 'UPDATE', 'pasien', id); return { id };
});
route('delete', '/api/pasien/:id', ['admin'], async (req, u) => {
  const id = int(req.params.id, 'ID');
  await q('DELETE FROM pasien WHERE id_pasien=?', [id]);
  await audit(u, 'DELETE', 'pasien', id); return { id };
});

// CRUD obat
const obatVal = b => [teks(b.nama_obat, 'Nama obat', 100), int(b.harga, 'Harga'), int(b.stok, 'Stok')];
route('get', '/api/obat', SEMUA, req => q('SELECT * FROM obat WHERE nama_obat LIKE ? ORDER BY id_obat DESC LIMIT 20', [`%${req.query.cari || ''}%`]));
route('post', '/api/obat', ['admin'], async (req, u) => {
  const r = await q('INSERT INTO obat (nama_obat,harga,stok) VALUES (?,?,?)', obatVal(req.body));
  await audit(u, 'INSERT', 'obat', r.insertId); return { id: r.insertId };
});
route('put', '/api/obat/:id', ['admin'], async (req, u) => {
  const id = int(req.params.id, 'ID');
  await q('UPDATE obat SET nama_obat=?,harga=?,stok=? WHERE id_obat=?', [...obatVal(req.body), id]);
  await audit(u, 'UPDATE', 'obat', id); return { id };
});
route('delete', '/api/obat/:id', ['admin'], async (req, u) => {
  const id = int(req.params.id, 'ID');
  await q('DELETE FROM obat WHERE id_obat=?', [id]);
  await audit(u, 'DELETE', 'obat', id); return { id };
});

// Pencarian di tabel besar, 20 baris per halaman
route('get', '/api/kunjungan', SEMUA, async req => {
  const where = [], p = [], x = req.query;
  if (x.keluhan) { where.push('k.keluhan=?'); p.push(String(x.keluhan)); }
  if (x.no_rm) { where.push('p.no_rm=?'); p.push(String(x.no_rm)); }
  if (x.dari) { where.push('k.tanggal_kunjungan>=?'); p.push(String(x.dari)); }
  if (x.sampai) { where.push('k.tanggal_kunjungan<=?'); p.push(String(x.sampai)); }
  const page = Math.min(Math.max(parseInt(x.page) || 1, 1), 1000);
  const urut = x.dari || x.sampai ? 'k.tanggal_kunjungan DESC, k.id_kunjungan DESC' : 'k.id_kunjungan DESC';
  const rows = await q(`SELECT k.id_kunjungan,k.tanggal_kunjungan,p.no_rm,p.nama_pasien,d.nama_dokter,k.keluhan,k.biaya
    FROM kunjungan k JOIN pasien p USING(id_pasien) JOIN dokter d USING(id_dokter)
    ${where.length ? 'WHERE ' + where.join(' AND ') : ''} ORDER BY ${urut} LIMIT 21 OFFSET ${(page - 1) * 20}`, p);
  return { page, lanjut: rows.length > 20, rows: rows.slice(0, 20) };
});

// Transaksi: kunjungan + resep + stok + pembayaran, semua berhasil atau semua batal
route('post', '/api/transaksi', TULIS, async (req, u) => {
  const b = req.body, jumlah = int(b.jumlah, 'Jumlah'), idObat = int(b.id_obat, 'ID obat'), biaya = int(b.biaya, 'Biaya');
  if (!jumlah) throw bad('Jumlah minimal 1');
  if (!['tunai', 'debit', 'qris'].includes(b.metode)) throw bad('Metode tidak dikenal');
  const c = await db.getConnection();
  try {
    await c.beginTransaction();
    const s = await q('UPDATE obat SET stok=stok-? WHERE id_obat=? AND stok>=?', [jumlah, idObat, jumlah], c);
    if (!s.affectedRows) throw bad('Stok tidak cukup atau obat tidak ada');
    const [o] = await q('SELECT harga FROM obat WHERE id_obat=?', [idObat], c);
    const k = await q('INSERT INTO kunjungan (id_pasien,id_dokter,tanggal_kunjungan,keluhan,biaya) VALUES (?,?,CURDATE(),?,?)',
      [int(b.id_pasien, 'ID pasien'), int(b.id_dokter, 'ID dokter'), teks(b.keluhan, 'Keluhan', 150), biaya], c);
    await q('INSERT INTO resep (id_kunjungan,id_obat,jumlah,harga_satuan) VALUES (?,?,?,?)', [k.insertId, idObat, jumlah, o.harga], c);
    const total = biaya + jumlah * o.harga;
    await q('INSERT INTO pembayaran (id_kunjungan,total,metode) VALUES (?,?,?)', [k.insertId, total, b.metode], c);
    await audit(u, 'INSERT', 'kunjungan', k.insertId, c);
    await c.commit();
    return { id_kunjungan: k.insertId, total };
  } catch (e) { await c.rollback(); throw e; } finally { c.release(); }
});

route('get', '/api/laporan', ['admin', 'manajer'], async () => ({
  bulanan: await q(`SELECT DATE_FORMAT(tanggal_kunjungan,'%Y-%m') bulan, COUNT(*) kunjungan, SUM(biaya) total_biaya
    FROM kunjungan GROUP BY bulan ORDER BY bulan DESC LIMIT 12`),
  top_dokter: await q(`SELECT d.nama_dokter, d.spesialisasi, t.jumlah FROM
    (SELECT id_dokter, COUNT(*) jumlah FROM kunjungan GROUP BY id_dokter ORDER BY jumlah DESC LIMIT 10) t
    JOIN dokter d USING(id_dokter) ORDER BY t.jumlah DESC`)
}));

app.listen(env.PORT, () => console.log(`Aplikasi jalan di http://localhost:${env.PORT}`));
