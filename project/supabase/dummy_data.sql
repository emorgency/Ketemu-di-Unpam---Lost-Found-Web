-- Dummy data laporan kehilangan & penemuan (dengan gambar)
-- Jalankan di Supabase SQL Editor SETELAH menjalankan setup.sql dan seed.sql
-- dan SETELAH Anda sudah daftar minimal 2 user via /register
-- 
-- CARA PAKAI:
-- 1. Daftar 2 user via /register (mis. NIM 202101001 dan 202101002)
-- 2. Cek id mereka di tabel profiles: select id, nim, nama from public.profiles;
-- 3. Ganti USER_ID_1 dan USER_ID_2 di bawah dengan id yang sebenarnya
-- 4. Upload gambar ke Supabase Storage bucket 'item-photos' (publik)
-- 5. Ganti URL gambar di bawah dengan public URL yang sebenarnya
-- 6. Jalankan skrip ini

-- Contoh URL gambar (ganti dengan URL asli dari bucket item-photos Anda):
-- https://xxxxx.supabase.co/storage/v1/object/public/item-photos/dompet.jpg

-- ============================================================
-- STEP 1: Upload gambar dulu ke bucket 'item-photos' via Supabase Dashboard
--   Storage → item-photos → Upload → pilih file gambar
--   Pastikan bucket adalah PUBLIC (bisa dilihat tanpa login)
--   Catat public URL-nya (contoh: https://PROJECT.supabase.co/storage/v1/object/public/item-photos/dompet.jpg)
-- ============================================================

-- ============================================================
-- STEP 2: Masukkan id user yang sudah daftar
-- Jalankan ini dulu untuk lihat id user:
--   select id, nim, nama from public.profiles order by created_at;
-- ============================================================

-- Ganti UUID di bawah dengan id user yang sebenarnya dari hasil query di atas
-- CONTOH (hanya contoh, ganti dengan id asli):
--   @user1 = 'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee'  (NIM 202101001)
--   @user2 = 'ffffffff-1111-2222-3333-444444444444'  (NIM 202101002)

-- ============================================================
-- STEP 3: Insert kategori (kalau belum ada)
-- ============================================================
insert into public.categories (name, description) values
  ('Elektronik','HP, laptop, charger, earphone, dll'),
  ('Dompet & Surat','Dompet, KTP, KTM, STNK, kartu'),
  ('Tas & Koper','Tas ransel, selempang, koper'),
  ('Kunci','Kunci motor, mobil, loker, kos'),
  ('Pakaian & Aksesoris','Jaket, topi, jam, kacamata'),
  ('Dokumen & Buku','Buku, modul, sertifikat, map'),
  ('Lainnya','Barang lain yang relevan kampus')
on conflict (name) do nothing;

-- ============================================================
-- STEP 4: Insert barang + laporan kehilangan (DILAPORKAN → akan divalidasi petugas)
-- ============================================================
-- Contoh: ganti 'USER_ID_1' dengan id user asli, dan ganti URL gambar
insert into public.items (category_id, name, description, ciri_khusus, color, brand, model, serial_number, image_url, status, storage_location, created_by)
select c.id, 'Dompet kulit hitam', 'Dompet kulit berisi KTP dan uang tunai', 'Ada goresan di sudut kanan bawah', 'Hitam', 'Eiger', 'Classic', 'SN123456',
       'https://PROJECT.supabase.co/storage/v1/object/public/item-photos/dompet.jpg',
       'DILAPORKAN', 'Meja Lost & Found', 'USER_ID_1'
from public.categories c where c.name = 'Dompet & Surat'
on conflict (item_code) do nothing;

insert into public.items (category_id, name, description, ciri_khusus, color, brand, model, serial_number, image_url, status, storage_location, created_by)
select c.id, 'Laptop ASUS', 'Laptop gaming RAM 16GB', 'Stiker unik di tutup belakang', 'Hitam', 'ASUS', 'ROG Zephyrus', 'SN789012',
       'https://PROJECT.supabase.co/storage/v1/object/public/item-photos/laptop.jpg',
       'DILAPORKAN', 'Meja Lost & Found', 'USER_ID_1'
from public.categories c where c.name = 'Elektronik'
on conflict (item_code) do nothing;

insert into public.items (category_id, name, description, ciri_khusus, color, brand, model, serial_number, image_url, status, storage_location, created_by)
select c.id, 'Kunci motor', 'Kunci motor bebek dengan gantungan kunci', 'Gantungan berwarna merah', 'Hitam', NULL, NULL, NULL,
       'https://PROJECT.supabase.co/storage/v1/object/public/item-photos/kunci.jpg',
       'DILAPORKAN', 'Meja Lost & Found', 'USER_ID_2'
from public.categories c where c.name = 'Kunci'
on conflict (item_code) do nothing;

-- ============================================================
-- STEP 5: Insert laporan kehilangan (links ke items di atas)
-- ============================================================
-- Contoh: ganti 'USER_ID_1' dengan id user asli
insert into public.lost_reports (user_id, item_id, lost_location, lost_at, description, status)
select 'USER_ID_1', i.id, 'Gedung A Lt 2', '2026-09-20 10:00:00+07', 'Dompet hilang di kampus', 'DILAPORKAN'
from public.items i where i.name = 'Dompet kulit hitam'
on conflict (item_code) do nothing;

insert into public.lost_reports (user_id, item_id, lost_location, lost_at, description, status)
select 'USER_ID_1', i.id, 'Perpustakaan Kampus', '2026-09-21 14:30:00+07', 'Laptop hilang di meja studi', 'DILAPORKAN'
from public.items i where i.name = 'Laptop ASUS'
on conflict (item_code) do nothing;

insert into public.lost_reports (user_id, item_id, lost_location, lost_at, description, status)
select 'USER_ID_2', i.id, 'Parkir Motor Kampus', '2026-09-22 08:00:00+07', 'Kunci motor hilang di area parkir', 'DILAPORKAN'
from public.items i where i.name = 'Kunci motor'
on conflict (item_code) do nothing;

-- ============================================================
-- STEP 6: Insert barang ditemukan + laporan temuan (DILAPORKAN → siap divalidasi petugas)
-- ============================================================
insert into public.items (category_id, name, description, ciri_khusus, color, brand, model, serial_number, image_url, status, storage_location, created_by)
select c.id, 'Dompet kulit coklat', 'Dompec coklat diketemukan di aula', 'Ada foto anak di dalam', 'Coklat', NULL, NULL, NULL,
       'https://PROJECT.supabase.co/storage/v1/object/public/item-photos/dompet2.jpg',
       'DILAPORKAN', 'Aula Kampus', 'USER_ID_2'
from public.categories c where c.name = 'Dompet & Surat'
on conflict (item_code) do nothing;

insert into public.items (category_id, name, description, ciri_khusus, color, brand, model, serial_number, image_url, status, storage_location, created_by)
select c.id, 'Buku catatan', 'Buku catatan kuliah berwarna biru', 'Nama tertulis di cover depan', 'Biru', NULL, NULL, NULL,
       'https://PROJECT.supabase.co/storage/v1/object/public/item-photos/buku.jpg',
       'DILAPORKAN', 'Meja Lost & Found', 'USER_ID_1'
from public.categories c where c.name = 'Dokumen & Buku'
on conflict (item_code) do nothing;

insert into public.found_reports (user_id, item_id, found_location, found_at, description, status)
select 'USER_ID_2', i.id, 'Aula Kampus Lt 1', '2026-09-20 11:00:00+07', 'Dompet ditemukan di kursi aula', 'DILAPORKAN'
from public.items i where i.name = 'Dompet kulit coklat'
on conflict (item_code) do nothing;

insert into public.found_reports (user_id, item_id, found_location, found_at, description, status)
select 'USER_ID_1', i.id, 'Meja study perpustakaan', '2026-09-21 15:00:00+07', 'Buku catatan tersisa di meja', 'DILAPORKAN'
from public.items i where i.name = 'Buku catatan'
on conflict (item_code) do nothing;

-- ============================================================
-- SELESAI. Selanjutnya:
--   1. Login sebagai petugas (NIM 9001 / role LOST_FOUND_OFFICER)
--   2. Buka /officer/lost → Setujui laporan kehilangan (DILAPORKAN → DIVERIFIKASI)
--   3. Buka /officer/found → Validasi laporan temuan (DILAPORKAN → DIVERIFIKASI), lalu Terima fisik (DIVERIFIKASI → DITEMUKAN)
--   4. Buka /officer/matching → Cari kecocokan laporan kehilangan dengan barang ditemukan
--   5. Mahasiswa buka /search → lihat barang ditemukan → Ajukan Klaim
-- ============================================================
