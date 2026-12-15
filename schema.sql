-- Tugas Besar SBD - Kelompok 8 - Sistem Informasi Klinik (MySQL 8)
CREATE DATABASE tugas_klinik CHARACTER SET utf8mb4;
USE tugas_klinik;

CREATE TABLE pasien (
  id_pasien     INT AUTO_INCREMENT PRIMARY KEY,
  no_rm         VARCHAR(20)  NOT NULL UNIQUE,
  nama_pasien   VARCHAR(100) NOT NULL,
  jenis_kelamin ENUM('L','P') NOT NULL,
  tanggal_lahir DATE         NOT NULL,
  kota          VARCHAR(50)  NOT NULL,
  no_hp         VARBINARY(255) NULL,  -- disimpan terenkripsi (Tahap 6)
  INDEX idx_kota (kota)
);

CREATE TABLE dokter (
  id_dokter    INT AUTO_INCREMENT PRIMARY KEY,
  nama_dokter  VARCHAR(100) NOT NULL,
  spesialisasi VARCHAR(50)  NOT NULL,
  hari_praktik VARCHAR(20)  NOT NULL,
  INDEX idx_spesialisasi (spesialisasi)
);

-- Tabel besar (>= 1 juta baris)
CREATE TABLE kunjungan (
  id_kunjungan      INT AUTO_INCREMENT PRIMARY KEY,
  id_pasien         INT NOT NULL,
  id_dokter         INT NOT NULL,
  tanggal_kunjungan DATE NOT NULL,
  keluhan           VARCHAR(150) NOT NULL,
  biaya             INT NOT NULL CHECK (biaya >= 0),
  FOREIGN KEY (id_pasien) REFERENCES pasien(id_pasien),
  FOREIGN KEY (id_dokter) REFERENCES dokter(id_dokter),
  INDEX idx_keluhan (keluhan),
  INDEX idx_tanggal (tanggal_kunjungan)
);

CREATE TABLE obat (
  id_obat   INT AUTO_INCREMENT PRIMARY KEY,
  nama_obat VARCHAR(100) NOT NULL UNIQUE,
  harga     INT NOT NULL CHECK (harga > 0),
  stok      INT NOT NULL CHECK (stok >= 0)
);

CREATE TABLE resep (
  id_resep     INT AUTO_INCREMENT PRIMARY KEY,
  id_kunjungan INT NOT NULL,
  id_obat      INT NOT NULL,
  jumlah       INT NOT NULL CHECK (jumlah > 0),
  harga_satuan INT NOT NULL CHECK (harga_satuan > 0),
  UNIQUE (id_kunjungan, id_obat),
  FOREIGN KEY (id_kunjungan) REFERENCES kunjungan(id_kunjungan),
  FOREIGN KEY (id_obat) REFERENCES obat(id_obat)
);

CREATE TABLE pembayaran (
  id_pembayaran INT AUTO_INCREMENT PRIMARY KEY,
  id_kunjungan  INT NOT NULL UNIQUE,
  total         INT NOT NULL CHECK (total >= 0),
  metode        ENUM('tunai','debit','qris') NOT NULL,
  waktu_bayar   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (id_kunjungan) REFERENCES kunjungan(id_kunjungan)
);

CREATE TABLE pengguna (
  id_pengguna   INT AUTO_INCREMENT PRIMARY KEY,
  username      VARCHAR(50) NOT NULL UNIQUE,
  password_hash VARCHAR(100) NOT NULL,  -- bcrypt
  role          ENUM('admin','operator','manajer') NOT NULL
);

CREATE TABLE audit_log (
  id_log     BIGINT AUTO_INCREMENT PRIMARY KEY,
  pelaku     VARCHAR(100) NOT NULL,
  aksi       VARCHAR(10)  NOT NULL,
  tabel      VARCHAR(50)  NOT NULL,
  id_data    INT NOT NULL,
  keterangan VARCHAR(255),
  waktu      DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
);
