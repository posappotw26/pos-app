# Konfigurasi Google Cloud Console (POS App)

> **Status Dokumen (Dokumen Hidup / Editable):**
> Dokumen ini mencatat seluruh konfigurasi Google Cloud Console untuk fitur Google Sign-In. Perbarui file ini setiap kali ada penambahan SHA-1 (debug/release), perubahan *package name*, penambahan Test Users, atau pembaruan Client ID.
>
> **Aturan AI Agent:** Seluruh perubahan di Google Cloud Console dilakukan **secara manual oleh Developer**. AI Agent hanya memberikan panduan langkah-langkahnya dan memperbarui dokumen ini setelah Developer selesai melakukannya.

---

## 1. Checklist Persiapan & Status Saat Ini
- [x] Buat Project baru di Google Cloud Console (`posapp`).
- [x] Atur **OAuth Consent Screen** (tipe *External*, nama aplikasi `POS App`, email `posappotw26@gmail.com`).
- [x] Tambahkan email ke **Test Users** di menu **Audience** (`aldo.untag23@gmail.com`, `posappotw26@gmail.com`).
- [x] Pastikan `applicationId` (Package Name) di `android/app/build.gradle.kts` sudah final (`com.posapp.pos_app`).
- [x] Ambil **SHA-1 Fingerprint (Debug)** dari komputer lokal menggunakan perintah `.\gradlew signingReport`.
- [x] Buat **OAuth Client ID #1 — Tipe Android:** memasukkan Package Name `com.posapp.pos_app` dan SHA-1 Debug (untuk verifikasi *native* Google Sign-In di HP Android).
- [x] Buat **OAuth Client ID #2 — Tipe Web Application:** digunakan di Supabase Auth dan sebagai `serverClientId` di kode Flutter.
- [ ] *(Menjelang Rilis Play Store)* Buat **Homepage URL** & **Privacy Policy URL** (misal via GitHub Pages / Google Sites), lengkapi di menu **Branding**, lalu klik **Publish App** agar semua pengguna Gmail tanpa batas bisa login.
- [ ] *(Menjelang Rilis Play Store)* Tambahkan **SHA-1 Release** di menu **Clients** (tipe Android).

---

## 2. Data & Key Konfigurasi
- **Nama Project GCP:** `posapp`
- **Project ID:** `posapp-517104`
- **Organization:** `posappotw26-org`
- **Email Support & Kontak:** `posappotw26@gmail.com`
- **Tipe Audience & Status Publikasi:** `External` — Status: `Testing` (batas maksimal 100 *Test Users* selama belum dipublikasikan)
- **Daftar Test Users Aktif:**
  - `aldo.untag23@gmail.com`
  - `posappotw26@gmail.com`
- **Package Name (`applicationId`):** `com.posapp.pos_app`
- **SHA-1 Fingerprint (Debug):** `B7:9F:EB:C6:6B:58:9C:7F:22:F0:5A:4F:2B:7B:4C:9B:8C:BC:05:1E`
- **SHA-1 Fingerprint (Release):** `[isi nanti saat siap rilis Play Store]`
- **Android Client ID:** `426108628665-skreevmqmesd5lmqkdahtk218mi2a5m2.apps.googleusercontent.com`
- **Web Client ID (untuk Supabase & `serverClientId` di Flutter):** `426108628665-4h96frkcugc6ce1neeg9rr77rmv2jemr.apps.googleusercontent.com`


---

## 3. Penjelasan Fungsi Masing-Masing Konfigurasi
- **Android Client ID:** Berfungsi sebagai identitas resmi aplikasi di HP Android (diverifikasi lewat Package Name + SHA-1) agar *popup* pilih akun Google bisa muncul. Bekerja otomatis di belakang layar dan tidak perlu ditulis manual di kode Flutter.
- **Web Client ID:** Berfungsi sebagai jembatan ke server Supabase. Dipasang di kode Flutter (`serverClientId`) agar HP Android menerima **ID Token** yang valid untuk diserahkan ke Supabase Auth.
- **Test Users:** Selama status aplikasi masih `Testing`, hanya email di daftar ini yang bisa login Google. Jika ingin mengetes dengan email lain di HP lain, cukup tambahkan email tersebut ke menu **Audience → Test users**.

> **Catatan Keamanan:**
> Client Secret dicatat sementara di file ini atas izin Developer untuk memudahkan masa pengembangan. Pastikan repositori GitHub tetap **Private**, dan hapus baris `Web Client Secret` sebelum aplikasi dirilis atau jika GitHub Push Protection memblokir proses `git push`.

---

## 4. Log Perubahan
- **8 Des 2026:** Setup awal Google Cloud selesai — `applicationId` diubah ke `com.posapp.pos_app`, SHA-1 Debug diambil, project `posapp` dibuat, OAuth Consent Screen aktif, Android Client ID & Web Client ID dibuat, serta 2 Test Users ditambahkan.