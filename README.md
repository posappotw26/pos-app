# POS App

Aplikasi kasir (*Point of Sale*) **offline-first** berbasis Flutter & Supabase untuk UMKM multi-brand dan multi-cabang.

## Fitur Utama
- **Multi-Brand & Multi-Cabang:** Hingga 3 Brand dan 5 Cabang per Brand dengan Kode Cabang 6 karakter.
- **Autentikasi Owner & Staff:**
  - Owner: Login Google native + PIN 6 digit (dengan *progressive cooldown*, ikon mata, & proteksi PIN baru tidak boleh sama).
  - Staff: Login Kode Cabang (terisi otomatis dari kode terakhir + validasi perubahan kode) & buka shift dengan PIN 4 digit.
  - Kirim Kode Cabang & PIN langsung ke email karyawan.
- **Mesin Kasir & Keranjang:** Pencarian, filter kategori, varian produk, pesanan pending, diskon, pembayaran Tunai & QRIS (upload gambar QRIS), cetak struk Bluetooth thermal & kirim struk digital, serta Mode Layar Pelanggan (*Mirror 2 Device*).
- **Offline-First & Auto-Sync:** Seluruh transaksi & operasional tersimpan lokal di SQLite (`sqflite`) dan otomatis tersinkronisasi ke Supabase begitu koneksi internet kembali tersedia.
- **Laporan Penjualan:** Filter Harian, Mingguan, Bulanan, dan Tahunan per cabang atau gabungan semua cabang, grafik tren, produk terlaris, cetak ulang struk (maks 7 hari), dan Void transaksi berotorisasi PIN Owner.

## Struktur Proyek
- `lib/config/` — Konfigurasi publik & tema aplikasi.
- `lib/backend/` — Model data, database SQLite lokal (`database_lokal.dart`), dan layanan (`auth`, `toko`, `kasir`, `struk`, `sync`, `mirror`).
- `lib/frontend/` — Halaman Auth, Mesin Kasir, Dashboard Owner, Dashboard Staff, dan komponen UI bersama.
- `docs/` — Dokumentasi arsitektur, alur aplikasi, panduan setup Google Cloud & Supabase, serta skrip `SQL_SUPABASE.sql`.

## Menjalankan Proyek
```bash
flutter pub get
flutter run
```

## Pengujian
```bash
flutter analyze
flutter test
```
