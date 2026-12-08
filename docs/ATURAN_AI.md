# Aturan Kerja AI Agent (Antigravity) — POS App

> **Status Dokumen (Dokumen Hidup / Living Document):**
> Seluruh file `.md` di dalam folder `docs/` adalah **rancangan awal yang bersifat dinamis (*editable*) dan tidak pakem/fix**. Dokumentasi ini harus terus berkembang dan diperbarui mengikuti perubahan nyata pada kode dan fitur aplikasi.

---

## 1. Protokol Wajib Sebelum, Saat, dan Sesudah Ngoding
1. **Wajib Membaca Seluruh `docs/` Sebelum Bertindak:**
   - Di awal sesi atau sebelum membuat, mengubah, maupun memperbaiki kode, AI Agent **wajib membaca seluruh file dokumentasi** di folder `docs/`:
     1. `docs/ATURAN_AI.md`
     2. `docs/ALUR_APLIKASI.md`
     3. `docs/SETUP_GOOGLE_CLOUD.md`
     4. `docs/SETUP_SUPABASE.md`
   - Tujuannya agar arsitektur, penamaan, gaya UI, dan konfigurasi selalu konsisten.
2. **Wajib Sinkronisasi Dokumentasi:**
   - Setiap kali AI Agent menambah fitur, mengubah struktur folder, menambah/mengubah tabel database, atau mengubah alur halaman, AI Agent **diperbolehkan dan wajib memperbarui file `.md` terkait** (termasuk bagian *Log Perubahan*) agar dokumentasi selalu selaras 100% dengan kode terbaru.
3. **Batas Wewenang untuk Google Cloud & Supabase (Wajib Manual oleh Developer):**
   - AI Agent **DILARANG** melakukan perubahan otomatis ke Google Cloud Console maupun Supabase Dashboard (baik lewat CLI, MCP, maupun API admin).
   - Jika aplikasi membutuhkan perubahan di sisi cloud (seperti membuat tabel baru, mengaktifkan RLS & Policy, membuat *bucket* Storage, mengubah pengaturan Auth, atau menambah SHA-1), AI Agent **hanya boleh memberikan skrip (SQL) beserta langkah-langkah manual yang jelas dan runtut** agar Developer sendiri yang mengeksekusinya di dashboard.
   - Setelah Developer mengonfirmasi bahwa langkah manual tersebut sudah selesai dijalankan, barulah AI Agent memperbarui checklist dan daftar tabel/konfigurasi di `docs/SETUP_SUPABASE.md` atau `docs/SETUP_GOOGLE_CLOUD.md`.

---

## 2. Standar Arsitektur, Folder, & Penamaan Kode
- **Bahasa Penamaan:**
  - Gunakan **Bahasa Indonesia** untuk nama folder, nama file, nama kelas, variabel, fungsi, dan komentar kode.
  - **Pengecualian Istilah Teknis:** Gunakan **`config`** (bukan `konfig`) dan hindari istilah terjemahan kaku seperti `gerbang`.
  - **Aturan Nama Folder:** Dilarang menggunakan spasi pada nama folder (gunakan *underscore* `_` atau satu kata).
- **Pemisahan Jelas Frontend, Backend/Data, dan Config:**
  - Pisahkan secara tegas antara:
    - **Frontend / Tampilan (`frontend/` atau `halaman/` & `komponen/`):** Seluruh halaman UI, dipisahkan lagi per peran (Auth, Super Admin, Admin/Karyawan) serta komponen UI yang dipakai ulang.
    - **Backend / Data (`backend/` atau `data/` & `model/`):** Seluruh logika autentikasi, koneksi Supabase, database lokal SQLite (`sqflite`), mekanisme sinkronisasi offline-online, dan model data.
    - **Konfigurasi (`config/`):** Kredensial publik (`Project URL`, `Publishable Key`, `Web Client ID`), tema aplikasi, dan konstanta global.
  - AI Agent bebas mengatur susunan detail subfoldernya selama pemisahan antara bagian tampilan (frontend) dan data/logika (backend) langsung terlihat jelas dan mudah dicari.
- **Struktur Dangkal (*Flat Hierarchy*):** Hindari folder bertingkat-tingkat terlalu dalam agar proyek mudah dinavigasi.
- **Batas Panjang Nama File:** Maksimal **3 kata** per nama file (contoh: `halaman_masuk.dart`, `layanan_auth.dart`, `tema_aplikasi.dart`, `form_nama_brand.dart`).
- **Prioritas Library Bawaan:** Maksimalkan *built-in widget* dan library bawaan Flutter terlebih dahulu sebelum menambahkan *package* pihak ketiga baru di `pubspec.yaml`.
- **Arsitektur Offline-First:** Aplikasi kasir wajib tetap bisa berjalan lancar tanpa internet (simpan transaksi & data operasional ke SQLite lokal menggunakan `sqflite`, lalu sinkronkan ke Supabase saat koneksi kembali tersedia).

---

## 3. Standar Desain UI/UX
- **Palet Warna:** Kontras tinggi dengan dominasi warna **Putih dan Biru**.
- **Karakter Tampilan:** Modern, cepat, interaktif, ramah pemula, bersih, serta minim/tanpa logo dekoratif.
- **Aturan Komponen Utama:**
  - **Card:** Gunakan *card* dengan batas (*border*) atau elevasi yang jelas agar terpisah tegas dari warna *background* utama.
  - **Navigasi Bawah:** Gunakan **Floating Bottom Navigation Bar** dengan sudut membulat (*rounded corners*) dan jarak margin luar (*outer margin*) dari tepi layar.

---

## 4. Lingkungan Pengembangan & Pengujian
- **Editor:** Visual Studio Code / Antigravity.
- **Perangkat Uji Coba:** Aplikasi dijalankan dan dites langsung di **HP Android fisik** (via USB Debugging / `flutter run`).
- **Paket Utama yang Direncanakan:** `supabase_flutter`, `sqflite`, `path`, `http`, dan `google_sign_in` (untuk login native Android).