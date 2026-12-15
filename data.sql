-- Generator data Tugas Besar (recursive CTE MySQL 8). Jalankan SEKALI setelah schema.sql
SET SESSION cte_max_recursion_depth = 1000000;
SET @mulai = NOW(6);

INSERT INTO pasien (no_rm, nama_pasien, jenis_kelamin, tanggal_lahir, kota)
WITH RECURSIVE s AS (SELECT 1 n UNION ALL SELECT n+1 FROM s WHERE n < 10000)
SELECT CONCAT('RM-', LPAD(n,6,'0')),
  CONCAT(ELT(1+FLOOR(RAND()*12),'Andi','Budi','Citra','Dewi','Eka','Fajar','Gita','Hadi','Indah','Joko','Kartika','Lestari'),' ',
         ELT(1+FLOOR(RAND()*10),'Pratama','Saputra','Wijaya','Lestari','Hidayat','Nugroho','Permata','Santoso','Ramadhan','Utami')),
  IF(RAND()<0.55,'P','L'),
  DATE_SUB('2024-01-01', INTERVAL FLOOR(RAND()*25000) DAY),
  ELT(1+FLOOR(POW(RAND(),2)*8),'Surabaya','Sidoarjo','Gresik','Mojokerto','Malang','Lamongan','Pasuruan','Jombang')
FROM s;

INSERT INTO dokter (nama_dokter, spesialisasi, hari_praktik)
WITH RECURSIVE s AS (SELECT 1 n UNION ALL SELECT n+1 FROM s WHERE n < 3000)
SELECT CONCAT('dr. ', ELT(1+FLOOR(RAND()*10),'Agus','Bella','Candra','Dian','Endah','Feri','Gilang','Hana','Irfan','Maya'),' ',
         ELT(1+FLOOR(RAND()*8),'Kusuma','Wibowo','Anggraini','Setiawan','Maharani','Firmansyah','Puspita','Gunawan')),
  ELT(1+FLOOR(POW(RAND(),2)*7),'Umum','Anak','Penyakit Dalam','Gigi','Kandungan','THT','Mata'),
  ELT(1+FLOOR(RAND()*6),'Senin','Selasa','Rabu','Kamis','Jumat','Sabtu')
FROM s;

INSERT INTO obat (nama_obat, harga, stok)
WITH RECURSIVE s AS (SELECT 1 n UNION ALL SELECT n+1 FROM s WHERE n < 3000)
SELECT CONCAT(ELT(1+MOD(n,8),'Paracetamol','Amoxicillin','Ibuprofen','Cetirizine','Antasida','Vitamin C','Omeprazole','Salbutamol'),' varian ',n),
  2000 + FLOOR(POW(RAND(),2)*100)*500,
  100 + FLOOR(RAND()*900)
FROM s;

-- Tabel besar: 1.000.000 baris
INSERT INTO kunjungan (id_pasien, id_dokter, tanggal_kunjungan, keluhan, biaya)
WITH RECURSIVE s AS (SELECT 1 n UNION ALL SELECT n+1 FROM s WHERE n < 1000000)
SELECT 1 + FLOOR(POW(RAND(),2)*10000),
  1 + FLOOR(POW(RAND(),1.5)*3000),
  DATE_SUB('2026-12-13', INTERVAL FLOOR(POW(RAND(),1.3)*1095) DAY),
  ELT(1+FLOOR(POW(RAND(),2)*8),'Demam','Batuk Pilek','Sakit Kepala','Maag','Demam Tifoid','Sakit Gigi','Alergi','Sesak Napas'),
  50000 + FLOOR(POW(RAND(),2)*46)*10000
FROM s;

INSERT INTO resep (id_kunjungan, id_obat, jumlah, harga_satuan)
WITH RECURSIVE s AS (SELECT 1 n UNION ALL SELECT n+1 FROM s WHERE n < 20000)
SELECT s.n*40, o.id_obat, 1 + MOD(s.n,3), o.harga
FROM s JOIN obat o ON o.id_obat = 1 + FLOOR(POW(MOD(s.n*7919,10000)/10000,2)*3000);

INSERT INTO pembayaran (id_kunjungan, total, metode, waktu_bayar)
SELECT k.id_kunjungan, k.biaya + r.jumlah*r.harga_satuan,
  ELT(1+FLOOR(POW(RAND(),2)*3),'tunai','qris','debit'),
  TIMESTAMP(k.tanggal_kunjungan,'10:00:00')
FROM resep r JOIN kunjungan k ON k.id_kunjungan = r.id_kunjungan;

-- Semua akun dummy berpassword klinik123 (disimpan sebagai hash bcrypt)
INSERT INTO pengguna (username, password_hash, role)
WITH RECURSIVE s AS (SELECT 1 n UNION ALL SELECT n+1 FROM s WHERE n < 3000)
SELECT CASE n WHEN 1 THEN 'admin' WHEN 2 THEN 'operator' WHEN 3 THEN 'manajer' ELSE CONCAT('user',n) END,
  '$2b$10$3PiY85OESvPuz.24x0bTxe4OgHlbXiM4IpTf.Bkj.qTgaahVj2Bka',
  CASE n WHEN 1 THEN 'admin' WHEN 3 THEN 'manajer' ELSE 'operator' END
FROM s;

INSERT INTO audit_log (pelaku, aksi, tabel, id_data, keterangan)
WITH RECURSIVE s AS (SELECT 1 n UNION ALL SELECT n+1 FROM s WHERE n < 5000)
SELECT 'generator','INSERT','kunjungan',n,'data awal' FROM s;

SELECT TIMESTAMPDIFF(MICROSECOND,@mulai,NOW(6))/1000000 AS waktu_generate_detik;

SELECT 'pasien' tabel, COUNT(*) jumlah FROM pasien
UNION ALL SELECT 'dokter', COUNT(*) FROM dokter
UNION ALL SELECT 'obat', COUNT(*) FROM obat
UNION ALL SELECT 'kunjungan', COUNT(*) FROM kunjungan
UNION ALL SELECT 'resep', COUNT(*) FROM resep
UNION ALL SELECT 'pembayaran', COUNT(*) FROM pembayaran
UNION ALL SELECT 'pengguna', COUNT(*) FROM pengguna
UNION ALL SELECT 'audit_log', COUNT(*) FROM audit_log;

ANALYZE TABLE pasien, dokter, obat, kunjungan, resep, pembayaran, pengguna, audit_log;
SELECT table_name, ROUND(data_length/1024/1024,2) data_mb, ROUND(index_length/1024/1024,2) index_mb
FROM information_schema.TABLES WHERE table_schema='tugas_klinik';
