# Konfigurasi Supabase (POS App)

> **Status Dokumen (Dokumen Hidup / Editable):**
> Dokumen ini mencatat seluruh konfigurasi Supabase untuk backend, database, autentikasi, dan storage. Perbarui file ini setiap kali ada penambahan tabel SQL, perubahan RLS/Policy, pembuatan *bucket* Storage, atau pembaruan konfigurasi.
>
> **Aturan AI Agent:** Seluruh perubahan di Supabase Dashboard (menjalankan skrip SQL, membuat tabel, mengatur RLS/Policy, membuat *bucket* Storage, mengubah Auth) dilakukan **secara manual oleh Developer**. AI Agent hanya memberikan skrip SQL dan panduan langkah-langkahnya, lalu memperbarui dokumen ini setelah Developer selesai mengeksekusinya.

---

## 1. Checklist Persiapan & Status Saat Ini
- [x] Buat Project baru di Supabase (`pos-app`, Region: Southeast Asia / Singapore).
- [x] Hubungkan repositori GitHub (`posappotw26/pos-app`).
- [x] Aktifkan Provider **Google** di menu **Authentication → Sign In / Providers**.
- [x] Masukkan **Web Client ID** & **Web Client Secret** dari Google Cloud Console ke Provider Google.
- [x] Aktifkan opsi **Skip nonce checks** pada Provider Google (wajib untuk *native* Google Sign-In di Android).
- [x] Ambil **Project URL** dan **Publishable Key** dari menu **Project Settings → API Keys**.
- [ ] Buat skema tabel database, aktifkan **RLS (Row Level Security)**, dan buat **Policy** lewat SQL Editor (dikerjakan manual oleh Developer berdasarkan skrip SQL dari AI Agent).

---

## 2. Data & Key Konfigurasi
- **Nama Project:** `pos-app`
- **Region:** `Southeast Asia (Singapore / ap-southeast-1)`
- **Repositori GitHub Terhubung:** `posappotw26/pos-app`
- **Project URL:** `https://ahphkskehhzqwnrtajvy.supabase.co`
- **OAuth Callback URL:** `https://ahphkskehhzqwnrtajvy.supabase.co/auth/v1/callback`
- **Publishable Key (dipakai di kode Flutter):** `sb_publishable_465huJSqHb3glxehexePkA_vF0tWIxh`


---

## 3. Pengaturan Data Access & Catatan Penting untuk AI Agent
Saat pembuatan proyek, pengaturan **Data access** ditetapkan sebagai berikut:
- **Enable Data API:** Aktif (agar Flutter bisa mengakses database lewat REST/client API).
- **Grant API access to new tables automatically:** Aktif (agar tabel baru otomatis dapat diakses API selama development).
- **Enable RLS on new tables automatically:** Dimatikan secara sengaja agar tidak langsung memunculkan error `403` sebelum *policy* selesai dibuat.

**Aturan Wajib untuk AI Agent (Antigravity):**
1. Di kode Flutter (`supabase_flutter`), **hanya gunakan `Project URL` dan `Publishable Key`**. Jangan pernah memasukkan `Secret Key` ke dalam kode aplikasi mobile.
2. Setiap kali membuatkan skrip SQL untuk tabel baru, AI Agent **wajib menyertakan perintah `ALTER TABLE ... ENABLE ROW LEVEL SECURITY;` beserta Policy-nya secara eksplisit** agar keamanan tetap terjaga tanpa memicu error `403`.
3. **Keamanan:** Pastikan repositori GitHub tetap **Private**, dan hapus baris `Secret Key` dari file ini sebelum rilis atau jika GitHub Push Protection memblokir saat `git push`.

---

## 4. Daftar Tabel Database & Storage
*(Belum ada tabel atau bucket Storage yang dibuat. Bagian ini akan diperbarui setiap kali Developer selesai menjalankan skrip SQL baru di Supabase Dashboard).*

---

## 5. Log Perubahan
- **8 Des 2026:** Setup awal Supabase selesai — proyek `pos-app` (Singapore) dibuat, repositori GitHub terhubung, Google OAuth Provider aktif dengan *Skip nonce checks*, serta Project URL dan API Keys dicatat.