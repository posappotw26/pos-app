# Alur & Spesifikasi Aplikasi POS

> **Disclaimer (Dokumen Hidup / Editable):** Dokumen ini adalah rancangan awal sebagai acuan dasar bagi developer maupun AI Agent. Seluruh isi di dalamnya bersifat fleksibel—boleh diubah, ditambah, atau disempurnakan selama proses pengembangan. Setiap kali ada perubahan fitur, alur, atau arsitektur di aplikasi, dokumen ini wajib ikut diperbarui.

## 0. Tech Stack & Target Perangkat

- **Frontend & Bahasa:** Flutter & Dart (VS Code).
- **Database Lokal (Offline-First):** SQLite (`sqflite`).
- **Backend & Autentikasi:** Supabase (Database, Realtime, Storage) & Google Cloud Console (Google OAuth 2.0).
- **Version Control:** Git & GitHub.
- **Target Perangkat:** Seluruh perangkat **Android** (HP maupun Tablet).
- **Responsivitas Layar:** Wajib mendukung tampilan **Vertikal (Portrait)** maupun **Horizontal (Landscape)** secara adaptif.

---

## 1. Peran Pengguna & Batasan Data

- **Owner (Super Admin):** Pemilik bisnis. Maksimal mengelola **3 Brand**, dan setiap Brand maksimal memiliki **5 Cabang**.
- **Staff (Karyawan / Kasir):** Operasional kasir harian. Per cabang memiliki kuota **3 Slot Aktif** (`maks 3/3`) dan **2 Slot Cuti** (`maks 2/2`), masing-masing memiliki PIN pribadi.

---

## 2. Sistem Login & Autentikasi

### A. Keamanan PIN Owner (Berlaku di Login, Super PIN, & Konfirmasi Hapus/Void)

- PIN Owner **6 digit** dan PIN Karyawan **4 digit** wajib disimpan dalam bentuk _hash_ (bukan teks polos) di Supabase dan SQLite.
- **Aturan Percobaan & _Progressive Cooldown_:**
  - Maksimal **3 kali** percobaan salah (gagal ke-1 dan ke-2 masih bisa langsung mencoba).
  - Pada kegagalan **ke-3**, sistem memicu jeda (_cooldown_) **15 detik**.
  - Jika gagal lagi setelah _cooldown_ selesai, jeda bertambah **+15 detik** setiap kali gagal (30 detik, 45 detik, dan seterusnya).
  - Selama _cooldown_, pengguna tetap dapat mengetik PIN tetapi tombol **Submit/Masuk dinonaktifkan** dengan tampilan hitung mundur.
  - Status `jumlah_gagal` dan `waktu_selesai_cooldown` (_timestamp_) disimpan di SQLite agar tidak bisa diakali dengan menutup aplikasi (_swipe_) atau menekan tombol **Back**.
  - Hitungan otomatis di-reset ke 0 saat Owner **Logout**, berhasil memasukkan PIN dengan benar, atau berhasil verifikasi ulang via Google / Reset PIN.

### B. Sisi Owner (Super Admin)

- **Metode Login Google:** Menggunakan _native_ Google Sign-In (`google_sign_in`) di dalam aplikasi (tanpa membuka browser), lalu ditukar ke Supabase via `signInWithIdToken`.
- **Aturan Sesi:** Sesi lokal tetap aktif meski aplikasi ditutup (_swipe_ dari _recent apps_), hingga Owner menekan **Logout**.
- **Navigasi Halaman PIN Owner:** Dilengkapi tombol **Back** untuk kembali ke Halaman Masuk (halaman awal aplikasi).

#### 1. Tampilan Halaman Masuk (Dinamis Berdasarkan SQLite)

- **SQLite Kosong (Baru Install):** Hanya menampilkan tombol **Login dengan Google** dan **Login dengan Kode (Karyawan)**.
- **SQLite Terisi (Sudah Pernah Login):** Tombol utama berubah menjadi **Login dengan PIN (Owner)** + teks kecil email tersimpan, tombol sekunder **Masuk dengan Google / Ganti Akun**, serta **Login dengan Kode (Karyawan)**.

#### 2. Alur Masuk Owner

1. **Baru Install (SQLite Kosong):**
   - Wajib **Online** (jika offline, tolak dengan pesan butuh koneksi internet).
   - **Akun Baru:** Verifikasi Google → Halaman **Buat PIN (6 digit) & Konfirmasi** → Simpan profil & _hash_ PIN ke Supabase + SQLite → Langsung masuk **Dashboard (Tab Home)**.
   - **Akun Lama (Ganti HP):** Verifikasi Google → Tarik (_sync_) profil, _hash_ PIN, dan seluruh data toko ke SQLite → **Dashboard**.
   - **Akun Lama Terputus:** Jika sebelumnya sempat daftar tapi belum selesai buat PIN, arahkan kembali ke halaman Buat PIN.
2. **Akun Tersimpan (Login via PIN):**
   - Bisa **Online maupun Offline**.
   - Cocokkan _hash_ PIN dengan SQLite → Valid → **Dashboard** (sinkronisasi berjalan di latar belakang saat online).
3. **Klik "Masuk dengan Google / Ganti Akun" (Saat SQLite Terisi):**
   - Wajib **Online**.
   - **Pilih Akun Google yang Sama:** Data SQLite tidak dihapus (transaksi offline aman) → Langsung masuk **Dashboard tanpa PIN**.
   - **Pilih Akun Google Berbeda:** Cek apakah ada transaksi offline belum tersinkron. Jika ada, tahan dan minta sinkronisasi dulu. Jika aman, bersihkan SQLite → lanjut ke alur Akun Baru atau Akun Lama.
4. **Lupa PIN Owner:**
   - Wajib **Online** → Verifikasi ulang akun Google yang sama → Buat PIN baru & konfirmasi → Perbarui _hash_ PIN di Supabase & SQLite → **Dashboard**.

---

### C. Sisi Staff (Karyawan / Kasir)

- **Navigasi Halaman Login Kode:** Dilengkapi tombol **Back** untuk kembali ke Halaman Masuk (halaman awal aplikasi).
- **Kode Cabang:** Otomatis di-generate sistem sebanyak **6 karakter** (huruf kapital & angka, unik) saat cabang dibuat. Owner dapat menekan **Generate Ulang** kapan saja.
- **Jeda Perubahan Kode:** Jika Owner melakukan _generate ulang_ kode cabang, HP kasir yang sedang online menerima notifikasi peringatan dan diberi **jeda waktu 10 menit** untuk menyelesaikan transaksi sebelum otomatis _logout_.
- **Tombol "Minta Kode" (Darurat / Kepencet Logout — Wajib Online):**
  - Jika perangkat masih menyimpan jejak **ID Cabang terakhir**, sistem langsung mengirim notifikasi ke Owner pemilik cabang tersebut (_"Perangkat kasir di [Nama Cabang] meminta Kode Cabang"_).
  - Jika perangkat baru install (belum ada jejak cabang), muncul kolom input **Email Karyawan** terdaftar agar sistem dapat mencocokkan dan mengirim notifikasi ke Owner yang tepat.
- **Lupa PIN Karyawan:** Karyawan melapor ke Owner → Owner membuka **Kelola Karyawan** → klik **Reset PIN** → buat PIN baru (otomatis dapat dikirim ulang ke email karyawan jika terdaftar).
- **Alur Login Awal HP Kasir:**
  1. Wajib **Online** saat pertama kali setup perangkat.
  2. Masukkan **6 karakter Kode Cabang**.
  3. Sistem menarik data cabang, produk, daftar Staff aktif (_hash_ PIN), serta _hash_ **Super PIN Owner** ke SQLite → Masuk ke **Dashboard Staff (kondisi terkunci/blur)**.

---

## 3. Tata Letak Dashboard, Navigasi, & Notifikasi

### A. Header (2 Layer)

- **Layer 1 (Tetap):** Nama aplikasi (`POS App`).
- **Layer 2:**
  - **Kiri (Owner):** 1 tombol _dropdown/chip_ aktif (contoh: `Adidas • Cabang Surabaya ⌄`). Saat diklik, membuka **Bottom Sheet** berisi daftar Brand (maks 3) beserta Cabang & Alamat lengkapnya (maks 5 per brand).
  - **Kiri (Staff):** Teks statis nama Brand & Cabang (tidak bisa pindah cabang) + info nama kasir yang sedang bertugas.
  - **Kanan:** Ikon Notifikasi.

### B. Sistem Notifikasi

- **Sisi Owner:** Dilengkapi filter di bagian atas: **Semua** | **Pilih Brand** | **Pilih Cabang**. Menampilkan info transaksi selesai, permintaan **Minta Kode** dari perangkat kasir, status data offline yang belum tersinkron, serta aktivitas operasional cabang (seperti kasir buka/tutup shift).
- **Sisi Staff:** Otomatis khusus untuk cabangnya sendiri. Menampilkan info pembelian berhasil, pembaruan dari Owner (penambahan/edit produk, perubahan harga, diskon baru, reset kode cabang), serta peringatan sinkronisasi data offline.

### C. Floating Bottom Navbar (3 Tab)

1. **Mesin Kasir** (Kiri) — Operasional transaksi penjualan (tampilan & alur 100% sama antara Owner dan Staff).
2. **Home** (Tengah — _Tab Default_) — Diawali _Greeting Card_ di bagian atas, diikuti tombol-tombol menu fitur sesuai peran.
3. **Akun** (Kanan) — Informasi profil, keamanan, perangkat, pengaturan tema, bantuan, dan Logout.

---

## 4. Kondisi Awal Owner Baru (Empty State)

Jika Owner baru belum memiliki Brand dan Cabang:

- **Tab Home:** Fitur kelola disembunyikan. Menampilkan _card_ panduan dan tombol **Buat Brand & Cabang**.
  - _Step 1 (Form Brand):_ Nama Brand dan Kategori (Makanan & Minuman, Fashion, Retail, dll.).
  - _Step 2 (Form Cabang Pertama):_ Identitas Cabang (`Nama Brand - Cabang 1 - Kota/Label`), Alamat Lengkap, dan Nomor Telepon Toko (opsional).
  - Setelah selesai, Kode Cabang 6 karakter otomatis dibuat dan seluruh fitur di **Home** langsung terbuka.
- **Tab Mesin Kasir:** Menampilkan pesan arahan untuk membuat Brand & Cabang terlebih dahulu + tombol pintas ke form.
- **Tab Akun:** Dapat diakses normal.

---

## 5. Sistem Shift & Akses Mesin Kasir

- **Mode Staff (HP Kasir):**
  - Default tampilan Dashboard dalam kondisi **layar blur + tombol slide "Buka Kasir"**.
  - Karyawan _slide_ → masukkan PIN pribadi → layar terbuka dan transaksi tercatat atas nama karyawan tersebut.
  - **Akhiri Shift:** Mengembalikan layar ke kondisi blur (tetap berada di Dashboard, tidak logout aplikasi) agar karyawan shift berikutnya tinggal _slide_ dan memasukkan PIN-nya sendiri. Berjalan **100% offline**.
  - **Logout (di Tab Akun):** Keluar sepenuhnya dari cabang dan kembali ke Halaman Masuk.
- **Mode Owner:**
  - **Di HP Owner sendiri:** Pilih Brand & Cabang di Header → buka tab Mesin Kasir → **langsung terbuka dan siap transaksi** tanpa layar blur/PIN. Tersedia tombol _toggle_ sederhana **Mulai / Akhiri Shift** di pojok atas jika Owner ingin memisahkan laporan per shift.
  - **Di HP Kasir Cabang (Super PIN):** Saat layar kasir blur, Owner tinggal _slide_ dan masukkan **PIN Owner 6 digit (Super PIN)**. Karyawan memasukkan **PIN pribadi 4 digit**. Keypad shift menerima kedua panjang tersebut.

---

## 6. Fitur Tab Home (Sisi Owner)

Di bagian paling atas Tab Home terdapat **Card Sapaan (_Greeting Card_)** berisi _"Halo, [Nama Owner]"_ beserta ringkasan singkat (omzet hari ini & status sinkronisasi), diikuti **7 menu utama**:

### A. Kelola Brand & Cabang

- **Tampilan Utama:** Daftar **Card Brand** (maks 3). Tiap card menampilkan Nama Brand, Kategori, kuota cabang (misal `2/5 Cabang`), tombol **Edit Brand**, daftar cabang beserta alamat singkatnya, dan tombol `+ Tambah Cabang` langsung di dalam Card Brand (Brand otomatis terpilih; tombol nonaktif/hilang jika sudah 5/5).
- **Tambah Brand Baru:** Tombol `+ Tambah Brand` di bagian bawah layar (nonaktif/hilang jika sudah 3/3). Saat membuat Brand baru, Owner langsung diarahkan mengisi **Cabang 1** agar tidak ada Brand kosong tanpa cabang.
- **Edit Brand:** Ubah Nama Brand, Kategori, dan tombol **Hapus Brand**.
- **Detail & Edit Cabang:**
  - Ubah Nama/Label Cabang, Alamat Lengkap, Nomor Telepon/WA Toko (untuk struk), Status Cabang (Aktif / Tutup Sementara), dan tombol **Hapus Cabang**.
  - Kelola **Kode Cabang 6 karakter** (Salin / Generate Ulang).
  - **Info Perangkat Aktif:** Menampilkan jumlah perangkat kasir yang sedang login (misal `Perangkat Aktif: 1 HP`) beserta tombol **Logout Paksa** untuk memutus akses dari jarak jauh jika HP hilang/bermasalah.
- **Dukungan Mode Offline (Antrean Sinkronisasi):**
  - Tambah, edit, dan hapus Brand/Cabang tetap dapat dilakukan saat **offline**; perubahan langsung tampil di HP Owner dan masuk ke antrean sinkronisasi (_sync queue_) untuk dikirim ke Supabase saat online.
  - Pembaruan di HP Staff baru diterima setelah HP Owner dan HP Staff sama-sama terhubung ke internet.
  - Cabang yang dibuat saat offline langsung men-generate kode 6 karakter di lokal disertai label: _"Belum tersinkron (butuh internet agar bisa dipakai Staff)"_.
  - Penghapusan saat offline menggunakan _soft delete_ (`status: dihapus`) agar hilang dari UI Owner namun tetap tercatat di antrean sinkronisasi. Saat HP Staff kembali online setelah cabangnya dihapus, HP Staff otomatis _logout_ dengan pesan: _"Cabang ini sudah tidak aktif / dihapus oleh Owner"_.
- **Aturan Hapus (_Cascade Delete_ & Pengaman Berlapis ala GitHub):**
  - Menghapus Brand otomatis menghapus seluruh cabang, produk, karyawan, kode cabang, dan PIN yang terkait dengannya.
  - **Larangan Hapus Cabang Terakhir:** Jika sebuah Brand hanya memiliki 1 cabang tersisa, cabang tersebut tidak dapat dihapus; sistem mengarahkan Owner untuk menghapus Brand-nya jika ingin menghapus seluruhnya.
  - **Deteksi Otomatis (Saat Online):** Sistem memeriksa ke Supabase apakah masih ada perangkat Staff yang login atau shift kasir yang sedang aktif. Jika masih ada, penghapusan ditahan dengan info spesifik (nama kasir & cabang), disertai opsi darurat **"Paksa Hapus & Logout Semua Perangkat"**.
  - **Peringatan Mode Offline:** Jika Owner menghapus saat offline, tampilkan peringatan tambahan bahwa sistem tidak dapat memeriksa status kasir aktif di perangkat lain.
  - **Alur Konfirmasi Berlapis:**
    1. Klik **Hapus** → muncul dialog konfirmasi awal (_"Anda yakin ingin menghapus?"_).
    2. Jika klik **Yakin**, muncul **Card Warning** berisi daftar peringatan wajib (pastikan semua perangkat kasir sudah _logout_, tidak ada transaksi/pembayaran berjalan, dan seluruh data _offline_ sudah tersinkron).
    3. **Input Verifikasi:**
       - _Hapus Brand:_ Wajib mengetik **Nama Brand** + **PIN Owner (6 digit)**.
       - _Hapus Cabang:_ Menampilkan info Brand & Alamat lengkap, wajib mengetik **Nama/Label Cabang** + **PIN Owner (6 digit)**.
  - **Penanganan Cabang Aktif & Brand Terakhir:** Jika cabang aktif di Header dihapus, Header otomatis berpindah ke cabang lain yang tersedia. Jika Brand terakhir dihapus (sisa 0), Home otomatis kembali ke kondisi **Empty State**.

### B. Kelola Produk

- **Akses & Cakupan:** Berupa tombol menu terpisah di Tab Home. Otomatis menampilkan daftar produk milik **Brand yang sedang aktif di Header Layer 2**.
- **Tanpa Sistem Stok:** Aplikasi tidak menggunakan pelacakan angka stok. Ketersediaan produk diatur melalui tombol _switch_ sederhana **Tersedia / Habis** agar produk yang kosong dapat disembunyikan sementara dari kasir tanpa dihapus.
- **Harga Seragam per Produk:** Harga awal produk berlaku sama untuk seluruh cabang tempat produk tersebut ditampilkan (dapat diubah kapan saja melalui fitur Edit Produk).
- **Form Tambah & Edit Produk:**
  - **Foto Produk (Opsional):** Jika kosong, tampilkan inisial nama produk dengan latar warna lembut. Foto wajib dikompres sebelum disimpan agar ringan di SQLite dan sinkronisasi Supabase.
  - **Nama Produk & Kategori Produk:** Kategori menu/barang di dalam Brand (bebas ditambah oleh Owner, misal: _Kopi, Snack, Kaos, Sepatu_) untuk tab filter di Mesin Kasir.
  - **Harga Dasar.**
  - **Deskripsi / Catatan Produk (Opsional):** Untuk detail spesifikasi statis (misal lingkar pinggang, panjang lengan, bahan, komposisi).
  - **Grup Varian / Opsi Kustom (Opsional):** Bebas dibuat oleh Owner sesuai jenis UMKM (contoh: _Suhu_, _Topping_, _Level Pedas_, _Ukuran Sepatu/Baju_), masing-masing dapat diberi tambahan harga (`+Rp`), aturan **Pilih 1 / Pilih Banyak**, serta status **Wajib / Opsional**.
  - **Penempatan Cabang:** Daftar _checkbox_ cabang di dalam Brand aktif (maks 5 cabang), default mencentang cabang yang sedang aktif di Header, dilengkapi tombol cepat **"Pilih Semua Cabang"** agar produk dapat ditaruh di 1, beberapa, atau seluruh cabang sekaligus.
- **Edit & Hapus Produk:** Mendukung perubahan data dan penghapusan produk (mendukung mode offline melalui antrean sinkronisasi).

### C. Kelola Karyawan

- **Akses & Kuota:** Mengikuti **Cabang aktif di Header Layer 2**. Kuota per cabang terdiri dari **3 Slot Aktif** (`maks 3/3`) dan **2 Slot Cuti** (`maks 2/2`). Owner dapat melihat detail profil dan data seluruh karyawan.
- **Form Tambah & Edit:**
  - **Nama Karyawan.**
  - **Email Karyawan (Opsional):** Jika diisi (dan perangkat online), sistem dapat langsung mengirimkan **Kode Cabang (6 karakter)** dan **PIN awal** ke email karyawan saat pertama kali dibuat atau saat **Reset PIN**.
  - **PIN Pribadi (4 digit, disimpan dalam bentuk _hash_):** PIN antar karyawan di cabang yang sama (serta PIN Owner) tidak boleh kembar.
- **Mekanisme Cuti:**
  - Karyawan aktif dapat dipindahkan ke slot Cuti (misal Aktif jadi `2/3`, Cuti jadi `1/2`).
  - Selama berstatus Cuti, PIN otomatis nonaktif sementara (tidak bisa membuka shift) dan riwayat transaksi lama tetap aman.
  - Untuk mengaktifkan kembali karyawan dari slot Cuti, wajib tersedia ruang di slot Aktif (`< 3/3`).
- **Mode Offline:** Penambahan, edit, dan ubah status dapat dilakukan saat offline (masuk antrean sinkronisasi).

### D. Kelola Diskon

- **Akses:** Fitur terpisah di Tab Home agar kasir tidak dapat mengetik diskon sembarangan (mencegah kecurangan).
- **Form Promo:** Nama Diskon, Tipe (**Persen `%`** atau **Nominal `Rp`**), Minimal Belanja (opsional), Status Aktif/Nonaktif, dan _checkbox_ cabang mana saja yang memberlakukan promo tersebut.
- **Penggunaan di Kasir:** Kasir hanya memilih dari daftar diskon aktif yang sudah dibuat Owner.

### E. Pengaturan Pembayaran

- **Akses:** Mengikuti **Cabang aktif di Header Layer 2**.
- **Toggle Metode Bayar:** Aktif/nonaktifkan metode pembayaran **Tunai** dan **QRIS** untuk cabang tersebut.
- **Setup QRIS Statis (Lokal — Gratis / 0 Biaya Admin):**
  - Owner mengunggah gambar (dari galeri) atau _scan_ langsung **QRIS Statis Merchant** milik cabang (mendukung semua QRIS Merchant resmi dari **Bank** maupun **E-Wallet**).
  - **Validasi Otomatis QRIS Merchant:** Aplikasi memverifikasi _payload_ EMVCo standar (`000201`, tag _Merchant Account Information_, mata uang Rupiah `5303360`, kode negara `5802ID`, dan validasi CRC16). Jika Owner mengunggah QR pribadi (_QR Minta_) atau QR non-merchant, sistem otomatis menolak dengan pesan peringatan.
  - **Preview Nama Merchant:** Menampilkan nama merchant yang terbaca dari kode QRIS (misal: _"Terdeteksi: WARUNG KOPI SURABAYA"_) agar Owner yakin tidak salah unggah.
  - **Tombol Test QRIS:** Memunculkan **QRIS Statis** untuk uji coba _scan_ senilai **Rp 1.000** (nominal diinput manual oleh pelanggan) agar Owner dapat langsung mengetes dari HP sendiri.
  - **Catatan Informasi:** Menjelaskan bahwa metode ini gratis (0 biaya admin) dan konfirmasi status lunas dilakukan secara manual oleh kasir.

### F. Pengaturan Struk & Cetak

- **Akses:** Mengikuti **Cabang aktif di Header Layer 2**, dilengkapi **Live Preview** tampilan struk secara langsung.
- **Pengaturan Printer & Cetak:**
  - Koneksi (_scan_ & _pairing_) **Printer Thermal Bluetooth** + tombol **Test Print**.
  - Pilihan ukuran kertas: **58mm** (printer Bluetooth portable UMKM) dan **80mm** (printer meja).
  - Opsi _Auto-Print_ (cetak otomatis setelah pembayaran berhasil).
- **Struktur Struk (Permanen vs Toggle):**
  1. **Header:** Logo _(Toggle, otomatis hitam-putih)_, Nama Brand _(Permanen)_, Nama Cabang & Alamat _(Toggle)_, No. Telepon Cabang _(Toggle)_.
  2. _(Garis Pemisah)_
  3. **Info Transaksi:** No. Struk & Tanggal/Jam _(Permanen)_, Nama Kasir _(Toggle)_.
  4. _(Garis Pemisah)_
  5. **Detail Item _(Permanen)_:** Nama Produk, Varian/Opsi, `Qty x Harga`, Subtotal item.
  6. _(Garis Pemisah)_
  7. **Ringkasan Bayar _(Permanen)_:** Subtotal, Diskon (jika ada), **Total**, Metode Bayar, Tunai & Kembalian (jika tunai).
  8. _(Garis Pemisah)_
  9. **Footer:** Pesan Penutup kustom _(Toggle)_.
- **Output:** Cetak via Printer Thermal Bluetooth dan bagikan struk digital (gambar/WhatsApp).

### G. Laporan Penjualan & Riwayat Transaksi

- **Filter Periode & Cabang:** Dapat memilih **Per Hari (pilih tanggal), Per Minggu, Per Bulan, dan Per Tahun**, serta melihat **1 cabang aktif** atau **gabungan seluruh cabang** dalam 1 Brand.
- **Visualisasi & Ringkasan:** Dilengkapi **Grafik** tren penjualan, ringkasan Total Omzet, Jumlah Transaksi, rincian **Tunai vs QRIS**, dan daftar Produk Terlaris.
- **Riwayat & Cetak Ulang Struk:**
  - Menampilkan daftar transaksi lengkap (jam, kasir, total, metode bayar).
  - **Cetak Ulang Struk** dibatasi maksimal **7 hari ke belakang** (transaksi lebih dari 7 hari tetap bisa dilihat detailnya, namun tombol cetak ulang nonaktif).
  - Fitur **Batalkan Transaksi (Void)** dilindungi konfirmasi **PIN Owner**.
- **Catatan Offline:** Saat offline, laporan hanya menampilkan data lokal yang ada di perangkat dengan keterangan untuk terhubung ke internet guna memuat transaksi terbaru dari cabang lain.

---

## 7. Fitur Tab Home & Batasan Akses (Sisi Staff)

- **Card Sapaan (_Greeting Card_):** Menampilkan _"Halo, [Nama Kasir]"_ disertai info shift yang sedang berjalan (misal: _"Shift aktif sejak 08:00"_).
- **Menu yang Tersedia untuk Staff:**
  1. **Riwayat Transaksi (Shift / Cabang Ini):** Melihat daftar struk terbaru untuk **Cetak Ulang** (maks 7 hari) dan **Kirim Struk** (tanpa grafik omzet bulanan/tahunan).
  2. **Status Produk (Tersedia / Habis):** Hanya dapat mengubah _switch_ **Tersedia / Habis** saat barang mendadak kosong (tidak dapat menambah, mengedit harga, atau menghapus produk).
  3. **Pengaturan Printer Bluetooth:** Untuk _scan_, _reconnect_, dan _Test Print_ printer thermal.
- **Menu yang Disembunyikan dari Staff:** Kelola Brand & Cabang, Kelola Karyawan, Kelola Diskon, Pengaturan Pembayaran, Desain Pengaturan Struk, Laporan Penjualan Lengkap, dan Void Transaksi (butuh Super PIN Owner).

---

## 8. Tab Akun (Owner & Staff)

### A. Sisi Owner

- **Kartu Profil:** Foto Profil (dapat diedit & dikompres), Nama Pengguna (dapat diedit), dan Email Google (_read-only_).
- **Keamanan & Sinkronisasi:**
  - **Ubah PIN Owner:** Input PIN lama → buat PIN baru (6 digit) & konfirmasi.
  - **Status Sinkronisasi Data:** Menampilkan status koneksi, waktu terakhir sinkron, jumlah data mengantre (_pending sync_), dan tombol **"Sinkronkan Sekarang"**.
- **Perangkat & Tampilan:** Pintasan **Pengaturan Printer Bluetooth** dan **Tema Aplikasi** (_Terang, Gelap, Ikuti Sistem_).
- **Bantuan & Informasi:** **Hubungi Customer Service** (WhatsApp/Email), **Syarat & Ketentuan (_Terms of Service_)**, **Kebijakan Privasi (_Privacy Policy_)**, dan **Versi Aplikasi**.
- **Tombol Logout (Pengaman Offline):** Cek antrean sinkronisasi lokal; jika masih ada data offline belum terkirim, tampilkan peringatan agar Owner menyinkronkan data terlebih dahulu.

### B. Sisi Staff

- **Kartu Profil:** Foto (opsional), Nama Karyawan, Email (jika terdaftar), serta info Brand & Cabang tempat bertugas.
- **Pengaturan & Bantuan:** Status Sinkronisasi Data, Printer Bluetooth, Tema Aplikasi (_Terang, Gelap, Ikuti Sistem_), Hubungi CS, dan Versi Aplikasi.
- **Aksi Keluar:**
  - **Akhiri Shift:** Kembali ke layar blur (tetap di Dashboard untuk pergantian shift).
  - **Logout:** Keluar dari cabang ke Halaman Masuk (dilengkapi pengaman cek data offline belum tersinkron).

---

## 9. Mesin Kasir, Pembayaran, & Layar Pelanggan (Mirror 2 Device)

### A. Tampilan & Interaksi Mesin Kasir (Sama untuk Owner & Staff)

- **Bar Atas:** Kolom pencarian (_Search_), filter Kategori Produk, tombol _toggle_ **Grid View / List View**, serta tombol **Daftar Pending** dengan _badge_ jumlah pesanan tertunda (contoh: `Pending (2)`).
- **Tambah Produk:**
  - Produk **tanpa varian:** Cukup _tap_ pada _card_ (baik Grid maupun List View) untuk menambah `+1`, lalu muncul kontrol `- [jumlah] +` langsung di _card_.
  - Produk **dengan varian:** Saat di-_tap_, muncul _Bottom Sheet_ untuk memilih varian/opsi, lalu klik **Tambah**.
- **Bar Preview Singkat (Melayang di atas Bottom Navbar):** Menampilkan ringkasan pesanan yang sedang aktif (contoh: `3 Item • Rp 45.000`) dan tombol menuju **Detail Pesanan**.

### B. Halaman Detail Pesanan & Sistem Pending

- **Navigasi:** Tampilan layar penuh (_full screen_) **tanpa Bottom Navbar**, dilengkapi tombol **Back** di kiri atas untuk kembali ke Mesin Kasir.
- **Isi Halaman:** Daftar lengkap produk beserta sub-varian dan jumlah (`+ / -`), tombol **Pilih Diskon**, tombol **Tunda / Pending**, dan pilihan metode bayar (**Tunai** / **QRIS**).
- **Alur Pending:** Klik **Tunda / Pending** → muncul input label opsional (misal _"Meja 2"_ atau _"Bapak baju merah"_) → pesanan masuk ke tombol **`Pending`** di bar atas Mesin Kasir dan keranjang aktif kembali kosong agar kasir bisa melayani pelanggan lain.

### C. Alur Pembayaran & Layar Sukses

- **Tunai (100% Offline):** Klik **Bayar** → muncul _Bottom Sheet_/halaman input **Uang Diterima** (dilengkapi tombol nominal cepat: _Uang Pas_, _Rp 50.000_, _Rp 100.000_) dan hitung **Kembalian** otomatis → klik **Selesaikan Pembayaran**.
- **QRIS Statis (Offline — Nominal Diinput Pelanggan):**
  - Opsi QRIS aktif selama cabang sudah mengatur QRIS Merchant di **Pengaturan Pembayaran** (tidak butuh internet).
  - Aplikasi menampilkan QR merchant statis apa adanya; pelanggan memasukkan nominal total struk di aplikasi pembayaran.
  - Kasir memverifikasi uang masuk (via aplikasi merchant / _soundbox_ / bukti pelanggan) lalu menekan **"Konfirmasi Lunas"**.
- **Layar Pembayaran Berhasil:** Menampilkan status sukses, total bayar & kembalian (jika tunai), serta 3 tombol aksi:
  1. **Cetak Struk** (ke printer Bluetooth).
  2. **Kirim Struk** (ekspor gambar struk & bagikan ke WhatsApp, dll.).
  3. **Transaksi Baru** (kembali ke Mesin Kasir dalam kondisi kosong).

### D. Layar Pelanggan / Mirror 2 Device (Supabase Realtime — Wajib Online)

- **Setup Perangkat ke-2:** Perangkat ke-2 masuk melalui mode khusus **"Layar Pelanggan"** cukup dengan memasukkan **6 karakter Kode Cabang** (tanpa perlu PIN shift).
- **Pembatasan Mirror:** Sinkronisasi tampilan (_mirroring_) hanya aktif mulai saat HP Kasir masuk ke halaman **Detail Pesanan** hingga **pembayaran selesai**:
  1. _Saat kasir memilih produk:_ Layar Pelanggan menampilkan layar _standby_ (Nama Brand & _"Selamat Datang"_).
  2. _Saat kasir masuk Detail Pesanan:_ Layar Pelanggan otomatis menampilkan rincian pesanan & total harga secara _real-time_.
  3. _Saat kasir memilih QRIS:_ Layar Pelanggan otomatis menampilkan **QRIS Statis** ukuran besar beserta nominal yang harus dimasukkan pelanggan.
  4. _Saat pembayaran lunas:_ Layar Pelanggan menampilkan _"Pembayaran Berhasil, Terima Kasih!"_ beberapa detik lalu kembali ke layar _standby_.

---

## 10. Alur Data (Offline-First)

- Seluruh transaksi kasir, pergantian shift, pesanan pending, dan perubahan manajemen toko (Brand, Cabang, Produk, Karyawan, Diskon, Pembayaran, Struk, Profil) disimpan terlebih dahulu ke SQLite (`sqflite`) melalui antrean sinkronisasi (_sync queue_) agar operasional tidak terhenti saat internet mati.
- Sinkronisasi dua arah dengan Supabase berjalan otomatis di latar belakang ketika perangkat kembali online.
