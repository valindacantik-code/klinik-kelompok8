-- Akun khusus aplikasi (bukan root), least privilege
CREATE USER IF NOT EXISTS 'klinik_app'@'localhost' IDENTIFIED BY 'Klinik_App_2026';
GRANT SELECT, INSERT, UPDATE, DELETE ON tugas_klinik.pasien TO 'klinik_app'@'localhost';
GRANT SELECT, INSERT, UPDATE, DELETE ON tugas_klinik.obat TO 'klinik_app'@'localhost';
GRANT SELECT, INSERT ON tugas_klinik.kunjungan TO 'klinik_app'@'localhost';
GRANT SELECT, INSERT ON tugas_klinik.resep TO 'klinik_app'@'localhost';
GRANT SELECT, INSERT ON tugas_klinik.pembayaran TO 'klinik_app'@'localhost';
GRANT SELECT ON tugas_klinik.dokter TO 'klinik_app'@'localhost';
GRANT SELECT ON tugas_klinik.pengguna TO 'klinik_app'@'localhost';
GRANT INSERT ON tugas_klinik.audit_log TO 'klinik_app'@'localhost';
