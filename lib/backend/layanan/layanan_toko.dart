import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../config/config_aplikasi.dart';
import '../data/database_lokal.dart';
import '../model/model_brand.dart';
import '../model/model_diskon.dart';
import '../model/model_karyawan.dart';
import '../model/model_pengaturan.dart';
import '../model/model_produk.dart';
import 'util_keamanan.dart';

class HasilOperasi {
  const HasilOperasi({
    required this.sukses,
    this.pesan = '',
    this.data,
  });

  final bool sukses;
  final String pesan;
  final dynamic data;
}

/// Layanan CRUD Offline-First untuk Brand, Cabang, Produk, Karyawan, Diskon, Pembayaran, & Struk.
class LayananToko {
  LayananToko._();

  static final LayananToko instansi = LayananToko._();
  final DatabaseLokal _lokal = DatabaseLokal.instansi;

  /// Notifier reaktif global agar Mesin Kasir & seluruh halaman otomatis refresh
  /// setiap kali ada perubahan produk, status tersedia/habis, cabang, diskon, atau sinkronisasi.
  final ValueNotifier<int> sinyalPerubahan = ValueNotifier<int>(0);

  void beritahuPerubahan() {
    sinyalPerubahan.value++;
  }

  SupabaseClient get _supabase => Supabase.instance.client;

  Future<bool> _kirimAtauAntre({
    required String tabel,
    required String aksi,
    required String dataId,
    required Map<String, dynamic> payloadRemote,
  }) async {
    final online = await UtilKeamanan.cekKoneksiInternet();
    if (online && _supabase.auth.currentUser != null) {
      try {
        if (aksi == 'upsert') {
          await _supabase.from(tabel).upsert(payloadRemote);
        } else if (aksi == 'update') {
          final kolomKunci =
              (tabel == 'pengaturan_bayar' || tabel == 'pengaturan_struk')
                  ? 'cabang_id'
                  : 'id';
          await _supabase.from(tabel).update(payloadRemote).eq(kolomKunci, dataId);
        } else if (aksi == 'delete') {
          await _supabase.from(tabel).delete().eq('id', dataId);
        }
        beritahuPerubahan();
        return true;
      } catch (_) {
        // Fallback ke antrean sinkronisasi lokal
      }
    }

    await _lokal.tambahAntreanSync(
      tabelTujuan: tabel,
      aksi: aksi,
      dataId: dataId,
      payload: payloadRemote,
    );
    beritahuPerubahan();
    return false;
  }

  // =========================================================
  // BRAND & CABANG
  // =========================================================

  /// Membuat Brand baru sekaligus Cabang 1 agar tidak ada Brand kosong tanpa cabang.
  Future<HasilOperasi> buatBrandDenganCabangPertama({
    required String ownerId,
    required String namaBrand,
    required String kategoriBrand,
    required String namaCabang,
    required String alamatCabang,
    String teleponCabang = '',
  }) async {
    final brandAda = await _lokal.ambilSemuaBrandAktif();
    if (brandAda.length >= ConfigAplikasi.batasBrand) {
      return const HasilOperasi(
        sukses: false,
        pesan: 'Kuota Brand sudah penuh (maksimal 3 Brand per Owner).',
      );
    }

    final sekarang = DateTime.now().toIso8601String();
    final brandId = UtilKeamanan.buatUuid();
    final cabangId = UtilKeamanan.buatUuid();
    final kodeCabang = UtilKeamanan.buatKodeCabang();

    var brand = Brand(
      id: brandId,
      ownerId: ownerId,
      nama: namaBrand.trim(),
      kategori: kategoriBrand.trim(),
      status: 'aktif',
      sudahTersinkron: false,
      dibuatPada: sekarang,
      diperbaruiPada: sekarang,
    );

    var cabang = Cabang(
      id: cabangId,
      brandId: brandId,
      ownerId: ownerId,
      nama: namaCabang.trim(),
      alamat: alamatCabang.trim(),
      telepon: teleponCabang.trim(),
      kodeCabang: kodeCabang,
      status: 'aktif',
      sudahTersinkron: false,
      dibuatPada: sekarang,
      diperbaruiPada: sekarang,
    );

    final syncBrand = await _kirimAtauAntre(
      tabel: 'brand',
      aksi: 'upsert',
      dataId: brandId,
      payloadRemote: brand.keMapRemote(),
    );
    final syncCabang = await _kirimAtauAntre(
      tabel: 'cabang',
      aksi: 'upsert',
      dataId: cabangId,
      payloadRemote: cabang.keMapRemote(),
    );

    brand = brand.salinDengan(sudahTersinkron: syncBrand);
    cabang = cabang.salinDengan(sudahTersinkron: syncCabang);

    await _lokal.simpanBrand(brand);
    await _lokal.simpanCabang(cabang);

    // Buat pengaturan bayar & struk bawaan untuk cabang pertama
    final bayar = PengaturanBayar.bawaan(cabangId: cabangId, ownerId: ownerId);
    final struk = PengaturanStruk.bawaan(cabangId: cabangId, ownerId: ownerId);
    await _lokal.simpanPengaturanBayar(bayar);
    await _lokal.simpanPengaturanStruk(struk);
    await _kirimAtauAntre(
      tabel: 'pengaturan_bayar',
      aksi: 'upsert',
      dataId: cabangId,
      payloadRemote: bayar.keMapRemote(),
    );
    await _kirimAtauAntre(
      tabel: 'pengaturan_struk',
      aksi: 'upsert',
      dataId: cabangId,
      payloadRemote: struk.keMapRemote(),
    );

    await _lokal.simpanNilaiSesi('cabang_aktif_id', cabangId);

    return HasilOperasi(
      sukses: true,
      pesan: syncCabang
          ? 'Brand & Cabang berhasil dibuat dengan kode $kodeCabang.'
          : 'Brand & Cabang disimpan lokal (kode $kodeCabang). Butuh internet agar bisa dipakai Staff.',
      data: (brand: brand, cabang: cabang),
    );
  }

  Future<HasilOperasi> tambahCabang({
    required String ownerId,
    required String brandId,
    required String namaCabang,
    required String alamatCabang,
    String teleponCabang = '',
  }) async {
    final cabangAda = await _lokal.ambilCabangAktif(brandId: brandId);
    if (cabangAda.length >= ConfigAplikasi.batasCabangPerBrand) {
      return const HasilOperasi(
        sukses: false,
        pesan: 'Kuota cabang untuk Brand ini sudah penuh (maksimal 5 Cabang).',
      );
    }

    final sekarang = DateTime.now().toIso8601String();
    final cabangId = UtilKeamanan.buatUuid();
    final kodeCabang = UtilKeamanan.buatKodeCabang();

    var cabang = Cabang(
      id: cabangId,
      brandId: brandId,
      ownerId: ownerId,
      nama: namaCabang.trim(),
      alamat: alamatCabang.trim(),
      telepon: teleponCabang.trim(),
      kodeCabang: kodeCabang,
      status: 'aktif',
      sudahTersinkron: false,
      dibuatPada: sekarang,
      diperbaruiPada: sekarang,
    );

    final tersinkron = await _kirimAtauAntre(
      tabel: 'cabang',
      aksi: 'upsert',
      dataId: cabangId,
      payloadRemote: cabang.keMapRemote(),
    );
    cabang = cabang.salinDengan(sudahTersinkron: tersinkron);
    await _lokal.simpanCabang(cabang);

    final bayar = PengaturanBayar.bawaan(cabangId: cabangId, ownerId: ownerId);
    final struk = PengaturanStruk.bawaan(cabangId: cabangId, ownerId: ownerId);
    await _lokal.simpanPengaturanBayar(bayar);
    await _lokal.simpanPengaturanStruk(struk);
    await _kirimAtauAntre(
      tabel: 'pengaturan_bayar',
      aksi: 'upsert',
      dataId: cabangId,
      payloadRemote: bayar.keMapRemote(),
    );
    await _kirimAtauAntre(
      tabel: 'pengaturan_struk',
      aksi: 'upsert',
      dataId: cabangId,
      payloadRemote: struk.keMapRemote(),
    );

    return HasilOperasi(
      sukses: true,
      pesan: tersinkron
          ? 'Cabang baru dibuat (Kode: $kodeCabang).'
          : 'Cabang dibuat offline (Kode: $kodeCabang — belum tersinkron).',
      data: cabang,
    );
  }

  Future<HasilOperasi> ubahBrand({
    required Brand brand,
    required String namaBaru,
    required String kategoriBaru,
  }) async {
    final sekarang = DateTime.now().toIso8601String();
    var terbaru = brand.salinDengan(
      nama: namaBaru.trim(),
      kategori: kategoriBaru.trim(),
      diperbaruiPada: sekarang,
    );
    final tersinkron = await _kirimAtauAntre(
      tabel: 'brand',
      aksi: 'upsert',
      dataId: terbaru.id,
      payloadRemote: terbaru.keMapRemote(),
    );
    terbaru = terbaru.salinDengan(sudahTersinkron: tersinkron);
    await _lokal.simpanBrand(terbaru);
    return HasilOperasi(
      sukses: true,
      pesan: 'Brand berhasil diperbarui.',
      data: terbaru,
    );
  }

  Future<HasilOperasi> ubahCabang({
    required Cabang cabang,
    required String namaBaru,
    required String alamatBaru,
    required String teleponBaru,
    required String statusBaru,
  }) async {
    final sekarang = DateTime.now().toIso8601String();
    var terbaru = cabang.salinDengan(
      nama: namaBaru.trim(),
      alamat: alamatBaru.trim(),
      telepon: teleponBaru.trim(),
      status: statusBaru,
      diperbaruiPada: sekarang,
    );
    final tersinkron = await _kirimAtauAntre(
      tabel: 'cabang',
      aksi: 'upsert',
      dataId: terbaru.id,
      payloadRemote: terbaru.keMapRemote(),
    );
    terbaru = terbaru.salinDengan(sudahTersinkron: tersinkron);
    await _lokal.simpanCabang(terbaru);
    return HasilOperasi(
      sukses: true,
      pesan: 'Data cabang berhasil diperbarui.',
      data: terbaru,
    );
  }

  Future<HasilOperasi> generateUlangKodeCabang(Cabang cabang) async {
    final sekarang = DateTime.now().toIso8601String();
    final kodeBaru = UtilKeamanan.buatKodeCabang();
    var terbaru = cabang.salinDengan(
      kodeCabang: kodeBaru,
      kodeDiubahPada: sekarang,
      diperbaruiPada: sekarang,
    );

    final tersinkron = await _kirimAtauAntre(
      tabel: 'cabang',
      aksi: 'upsert',
      dataId: terbaru.id,
      payloadRemote: terbaru.keMapRemote(),
    );
    terbaru = terbaru.salinDengan(sudahTersinkron: tersinkron);
    await _lokal.simpanCabang(terbaru);

    await tambahNotifikasi(
      ownerId: cabang.ownerId,
      brandId: cabang.brandId,
      cabangId: cabang.id,
      targetPeran: 'staff',
      judul: 'Kode Cabang Diperbarui',
      pesan:
          'Owner mengubah Kode Cabang ${cabang.nama}. Perangkat kasir memiliki jeda 10 menit sebelum logout otomatis.',
      tipe: 'peringatan',
    );

    return HasilOperasi(
      sukses: true,
      pesan:
          'Kode cabang baru: $kodeBaru. Kasir aktif diberi jeda 10 menit saat online.',
      data: terbaru,
    );
  }

  Future<HasilOperasi> logoutPaksaPerangkatCabang(Cabang cabang) async {
    final online = await UtilKeamanan.cekKoneksiInternet();
    if (!online) {
      return const HasilOperasi(
        sukses: false,
        pesan: 'Butuh koneksi internet untuk mengeluarkan perangkat kasir dari jarak jauh.',
      );
    }

    try {
      await _supabase
          .from('perangkat_cabang')
          .update({'logout_paksa': true, 'aktif': false})
          .eq('cabang_id', cabang.id);
    } catch (_) {}

    final terbaru = cabang.salinDengan(jumlahPerangkatAktif: 0);
    await _lokal.simpanCabang(terbaru);
    return const HasilOperasi(
      sukses: true,
      pesan: 'Perintah Logout Paksa telah dikirim ke semua perangkat cabang.',
    );
  }

  /// Mengecek apakah ada perangkat/shift aktif di server sebelum hapus Brand/Cabang.
  Future<({bool online, int jumlahPerangkatAktif, String info})>
      cekStatusAktifOnline({
    String? brandId,
    String? cabangId,
  }) async {
    final online = await UtilKeamanan.cekKoneksiInternet();
    if (!online) {
      return (
        online: false,
        jumlahPerangkatAktif: 0,
        info:
            'Anda sedang OFFLINE. Sistem tidak dapat memeriksa apakah masih ada kasir aktif di perangkat lain.',
      );
    }

    try {
      var query = _supabase
          .from('perangkat_cabang')
          .select('id, nama_kasir_aktif, cabang_id')
          .eq('aktif', true);
      if (cabangId != null) {
        query = query.eq('cabang_id', cabangId);
      }
      final hasil = await query;
      if (hasil.isNotEmpty) {
        return (
          online: true,
          jumlahPerangkatAktif: hasil.length,
          info:
              'Masih terdeteksi ${hasil.length} perangkat kasir aktif yang sedang login.',
        );
      }
    } catch (_) {}

    return (online: true, jumlahPerangkatAktif: 0, info: '');
  }

  /// Soft-delete Cabang (larangan hapus cabang terakhir pada sebuah Brand).
  Future<HasilOperasi> hapusCabang(Cabang cabang) async {
    final semuaCabangBrand =
        await _lokal.ambilCabangAktif(brandId: cabang.brandId);
    if (semuaCabangBrand.length <= 1) {
      return const HasilOperasi(
        sukses: false,
        pesan:
            'Cabang terakhir tidak dapat dihapus. Jika ingin menghapus seluruhnya, hapus Brand-nya melalui menu Edit Brand.',
      );
    }

    final sekarang = DateTime.now().toIso8601String();
    final dihapus = cabang.salinDengan(
      status: 'dihapus',
      diperbaruiPada: sekarang,
    );
    await _lokal.simpanCabang(dihapus);
    await _kirimAtauAntre(
      tabel: 'cabang',
      aksi: 'update',
      dataId: cabang.id,
      payloadRemote: {'status': 'dihapus', 'diperbarui_pada': sekarang},
    );

    // Pindahkan cabang aktif jika yang dihapus sedang terpilih di Header
    final cabangAktif = await _lokal.ambilNilaiSesi('cabang_aktif_id');
    if (cabangAktif == cabang.id) {
      final sisa = await _lokal.ambilCabangAktif();
      await _lokal.simpanNilaiSesi(
        'cabang_aktif_id',
        sisa.isNotEmpty ? sisa.first.id : null,
      );
    }

    return const HasilOperasi(
      sukses: true,
      pesan: 'Cabang berhasil dihapus.',
    );
  }

  /// Cascade soft-delete Brand beserta seluruh cabang, produk, karyawan, & diskonnya.
  Future<HasilOperasi> hapusBrand(Brand brand) async {
    final sekarang = DateTime.now().toIso8601String();

    final cabangs = await _lokal.ambilCabangAktif(brandId: brand.id);
    for (final c in cabangs) {
      await _lokal.simpanCabang(
        c.salinDengan(status: 'dihapus', diperbaruiPada: sekarang),
      );
      await _kirimAtauAntre(
        tabel: 'cabang',
        aksi: 'update',
        dataId: c.id,
        payloadRemote: {'status': 'dihapus', 'diperbarui_pada': sekarang},
      );

      final karyawans = await _lokal.ambilKaryawanCabang(c.id);
      for (final k in karyawans) {
        await _lokal.simpanKaryawan(
          k.salinDengan(status: 'dihapus', diperbaruiPada: sekarang),
        );
        await _kirimAtauAntre(
          tabel: 'karyawan',
          aksi: 'update',
          dataId: k.id,
          payloadRemote: {'status': 'dihapus', 'diperbarui_pada': sekarang},
        );
      }
    }

    final produks = await _lokal.ambilProdukBrand(brand.id);
    for (final p in produks) {
      await _lokal.simpanProduk(
        p.salinDengan(status: 'dihapus', diperbaruiPada: sekarang),
      );
      await _kirimAtauAntre(
        tabel: 'produk',
        aksi: 'update',
        dataId: p.id,
        payloadRemote: {'status': 'dihapus', 'diperbarui_pada': sekarang},
      );
    }

    final diskons = await _lokal.ambilDiskonBrand(brand.id);
    for (final d in diskons) {
      await _lokal.simpanDiskon(
        d.salinDengan(status: 'dihapus', diperbaruiPada: sekarang),
      );
      await _kirimAtauAntre(
        tabel: 'diskon',
        aksi: 'update',
        dataId: d.id,
        payloadRemote: {'status': 'dihapus', 'diperbarui_pada': sekarang},
      );
    }

    await _lokal.simpanBrand(
      brand.salinDengan(status: 'dihapus', diperbaruiPada: sekarang),
    );
    await _kirimAtauAntre(
      tabel: 'brand',
      aksi: 'update',
      dataId: brand.id,
      payloadRemote: {'status': 'dihapus', 'diperbarui_pada': sekarang},
    );

    final sisaCabang = await _lokal.ambilCabangAktif();
    await _lokal.simpanNilaiSesi(
      'cabang_aktif_id',
      sisaCabang.isNotEmpty ? sisaCabang.first.id : null,
    );

    return const HasilOperasi(
      sukses: true,
      pesan: 'Brand beserta seluruh cabangnya berhasil dihapus.',
    );
  }

  // =========================================================
  // PRODUK
  // =========================================================

  Future<HasilOperasi> simpanProduk(Produk produk) async {
    await _lokal.simpanProduk(produk);
    beritahuPerubahan();
    await _kirimAtauAntre(
      tabel: 'produk',
      aksi: 'upsert',
      dataId: produk.id,
      payloadRemote: produk.keMapRemote(),
    );
    await tambahNotifikasi(
      ownerId: produk.ownerId,
      brandId: produk.brandId,
      targetPeran: 'staff',
      judul: 'Pembaruan Produk',
      pesan: 'Produk "${produk.nama}" telah diperbarui oleh Owner.',
      tipe: 'info',
    );
    return HasilOperasi(
      sukses: true,
      pesan: 'Produk "${produk.nama}" berhasil disimpan.',
      data: produk,
    );
  }

  Future<HasilOperasi> ubahKetersediaanProduk(
    Produk produk,
    bool tersedia,
  ) async {
    final sekarang = DateTime.now().toIso8601String();
    final terbaru = produk.salinDengan(
      tersedia: tersedia,
      diperbaruiPada: sekarang,
    );
    await _lokal.simpanProduk(terbaru);
    beritahuPerubahan();
    await _kirimAtauAntre(
      tabel: 'produk',
      aksi: 'update',
      dataId: produk.id,
      payloadRemote: {'tersedia': tersedia, 'diperbarui_pada': sekarang},
    );
    return HasilOperasi(
      sukses: true,
      pesan: tersedia
          ? '${produk.nama} ditandai Tersedia.'
          : '${produk.nama} ditandai Habis.',
      data: terbaru,
    );
  }

  Future<HasilOperasi> hapusProduk(Produk produk) async {
    final sekarang = DateTime.now().toIso8601String();
    await _lokal.simpanProduk(
      produk.salinDengan(status: 'dihapus', diperbaruiPada: sekarang),
    );
    beritahuPerubahan();
    await _kirimAtauAntre(
      tabel: 'produk',
      aksi: 'update',
      dataId: produk.id,
      payloadRemote: {'status': 'dihapus', 'diperbarui_pada': sekarang},
    );
    return const HasilOperasi(sukses: true, pesan: 'Produk berhasil dihapus.');
  }

  Future<List<Produk>> ambilProdukUntukCabang({
    required String brandId,
    required String cabangId,
  }) async {
    final idBrand = brandId.trim();
    final idCabang = cabangId.trim();
    final semua = await _lokal.ambilProdukBrand(idBrand);
    final cabangBrand = await _lokal.ambilCabangAktif(brandId: idBrand);
    final setCabangValid = cabangBrand.map((c) => c.id.trim()).toSet();

    return semua.where((p) {
      if (p.cabangIds.isEmpty) return true;
      final bersih = p.cabangIds
          .map((id) => id.trim())
          .where((id) => id.isNotEmpty)
          .toSet();
      if (bersih.isEmpty || bersih.contains(idCabang)) return true;
      if (setCabangValid.isNotEmpty &&
          bersih.intersection(setCabangValid).isEmpty) {
        return true;
      }
      return false;
    }).toList();
  }

  // =========================================================
  // KARYAWAN (3 AKTIF + 2 CUTI PER CABANG)
  // =========================================================

  Future<HasilOperasi> simpanKaryawan({
    Karyawan? karyawanLama,
    required String ownerId,
    required String brandId,
    required String cabangId,
    required String nama,
    required String email,
    String? pinPolosBaru,
  }) async {
    final daftar = await _lokal.ambilKaryawanCabang(cabangId);
    final jumlahAktif = daftar.where((k) => k.aktif).length;

    if (karyawanLama == null &&
        jumlahAktif >= ConfigAplikasi.batasSlotAktifStaff) {
      return const HasilOperasi(
        sukses: false,
        pesan: 'Slot karyawan aktif cabang ini sudah penuh (maksimal 3/3).',
      );
    }

    // Validasi keunikan PIN (tidak boleh kembar dengan karyawan lain di cabang yang sama maupun PIN Owner)
    String pinHashFinal = karyawanLama?.pinHash ?? '';
    if (pinPolosBaru != null && pinPolosBaru.isNotEmpty) {
      if (pinPolosBaru.length != ConfigAplikasi.panjangPinStaff) {
        return const HasilOperasi(
          sukses: false,
          pesan: 'PIN karyawan wajib 4 digit angka.',
        );
      }

      // Cek bentrok dengan PIN Owner
      final profilOwner = await _lokal.ambilProfilOwner();
      if (profilOwner != null &&
          profilOwner.sudahAdaPin &&
          UtilKeamanan.verifikasiPin(
            pinInput: pinPolosBaru,
            idPemilik: profilOwner.id,
            hashTersimpan: profilOwner.pinHash!,
          )) {
        return const HasilOperasi(
          sukses: false,
          pesan: 'PIN karyawan tidak boleh sama dengan PIN Owner.',
        );
      }

      // Cek bentrok dengan karyawan lain di cabang yang sama (hash pakai cabangId sebagai salt)
      final hashKandidat = UtilKeamanan.hashPin(pinPolosBaru, cabangId);
      final bentrok = daftar.any(
        (k) => k.id != karyawanLama?.id && k.pinHash == hashKandidat,
      );
      if (bentrok) {
        return const HasilOperasi(
          sukses: false,
          pesan:
              'PIN ini sudah digunakan oleh karyawan lain di cabang yang sama. Gunakan PIN berbeda.',
        );
      }
      pinHashFinal = hashKandidat;
    }

    final sekarang = DateTime.now().toIso8601String();
    final karyawan = karyawanLama == null
        ? Karyawan(
            id: UtilKeamanan.buatUuid(),
            cabangId: cabangId,
            brandId: brandId,
            ownerId: ownerId,
            nama: nama.trim(),
            email: email.trim().toLowerCase(),
            pinHash: pinHashFinal,
            status: 'aktif',
            dibuatPada: sekarang,
            diperbaruiPada: sekarang,
          )
        : karyawanLama.salinDengan(
            nama: nama.trim(),
            email: email.trim().toLowerCase(),
            pinHash: pinHashFinal,
            diperbaruiPada: sekarang,
          );

    await _lokal.simpanKaryawan(karyawan);
    await _kirimAtauAntre(
      tabel: 'karyawan',
      aksi: 'upsert',
      dataId: karyawan.id,
      payloadRemote: karyawan.keMap(),
    );

    return HasilOperasi(
      sukses: true,
      pesan: karyawanLama == null
          ? 'Karyawan "${karyawan.nama}" berhasil ditambahkan.'
          : 'Data karyawan "${karyawan.nama}" diperbarui.',
      data: karyawan,
    );
  }

  Future<HasilOperasi> ubahStatusKaryawan(
    Karyawan karyawan,
    String statusBaru,
  ) async {
    final daftar = await _lokal.ambilKaryawanCabang(karyawan.cabangId);
    final jumlahAktif =
        daftar.where((k) => k.aktif && k.id != karyawan.id).length;
    final jumlahCuti =
        daftar.where((k) => k.cuti && k.id != karyawan.id).length;

    if (statusBaru == 'cuti' &&
        jumlahCuti >= ConfigAplikasi.batasSlotCutiStaff) {
      return const HasilOperasi(
        sukses: false,
        pesan: 'Slot Karyawan Nonaktif sudah penuh (maksimal 2/2).',
      );
    }
    if (statusBaru == 'aktif' &&
        jumlahAktif >= ConfigAplikasi.batasSlotAktifStaff) {
      return const HasilOperasi(
        sukses: false,
        pesan:
            'Slot Aktif sedang penuh (3/3). Nonaktifkan 1 karyawan aktif terlebih dahulu.',
      );
    }

    final sekarang = DateTime.now().toIso8601String();
    final terbaru = karyawan.salinDengan(
      status: statusBaru,
      diperbaruiPada: sekarang,
    );
    await _lokal.simpanKaryawan(terbaru);
    await _kirimAtauAntre(
      tabel: 'karyawan',
      aksi: 'update',
      dataId: karyawan.id,
      payloadRemote: {'status': statusBaru, 'diperbarui_pada': sekarang},
    );

    return HasilOperasi(
      sukses: true,
      pesan: statusBaru == 'cuti'
          ? '${karyawan.nama} dipindahkan ke Karyawan Nonaktif (PIN dinonaktifkan sementara).'
          : '${karyawan.nama} kembali aktif bertugas.',
      data: terbaru,
    );
  }

  Future<HasilOperasi> hapusKaryawan(Karyawan karyawan) async {
    final sekarang = DateTime.now().toIso8601String();
    await _lokal.simpanKaryawan(
      karyawan.salinDengan(status: 'dihapus', diperbaruiPada: sekarang),
    );
    await _kirimAtauAntre(
      tabel: 'karyawan',
      aksi: 'update',
      dataId: karyawan.id,
      payloadRemote: {'status': 'dihapus', 'diperbarui_pada': sekarang},
    );
    return const HasilOperasi(sukses: true, pesan: 'Karyawan berhasil dihapus.');
  }

  // =========================================================
  // DISKON
  // =========================================================

  Future<HasilOperasi> simpanDiskon(Diskon diskon) async {
    await _lokal.simpanDiskon(diskon);
    await _kirimAtauAntre(
      tabel: 'diskon',
      aksi: 'upsert',
      dataId: diskon.id,
      payloadRemote: diskon.keMapRemote(),
    );
    return HasilOperasi(
      sukses: true,
      pesan: 'Diskon "${diskon.nama}" berhasil disimpan.',
      data: diskon,
    );
  }

  Future<HasilOperasi> hapusDiskon(Diskon diskon) async {
    final sekarang = DateTime.now().toIso8601String();
    await _lokal.simpanDiskon(
      diskon.salinDengan(status: 'dihapus', diperbaruiPada: sekarang),
    );
    await _kirimAtauAntre(
      tabel: 'diskon',
      aksi: 'update',
      dataId: diskon.id,
      payloadRemote: {'status': 'dihapus', 'diperbarui_pada': sekarang},
    );
    return const HasilOperasi(sukses: true, pesan: 'Diskon berhasil dihapus.');
  }

  Future<List<Diskon>> ambilDiskonAktifCabang({
    required String brandId,
    required String cabangId,
  }) async {
    final semua = await _lokal.ambilDiskonBrand(brandId);
    return semua
        .where(
          (d) =>
              d.aktif &&
              (d.cabangIds.isEmpty || d.cabangIds.contains(cabangId)),
        )
        .toList();
  }

  // =========================================================
  // PENGATURAN PEMBAYARAN & STRUK
  // =========================================================

  Future<PengaturanBayar> ambilAtauBuatPengaturanBayar({
    required String cabangId,
    required String ownerId,
  }) async {
    final ada = await _lokal.ambilPengaturanBayar(cabangId);
    if (ada != null) return ada;
    final baru = PengaturanBayar.bawaan(cabangId: cabangId, ownerId: ownerId);
    await _lokal.simpanPengaturanBayar(baru);
    return baru;
  }

  Future<HasilOperasi> simpanPengaturanBayar(PengaturanBayar pengaturan) async {
    final terbaru = pengaturan.salinDengan(
      diperbaruiPada: DateTime.now().toIso8601String(),
    );
    await _lokal.simpanPengaturanBayar(terbaru);
    await _kirimAtauAntre(
      tabel: 'pengaturan_bayar',
      aksi: 'upsert',
      dataId: terbaru.cabangId,
      payloadRemote: terbaru.keMapRemote(),
    );
    return HasilOperasi(
      sukses: true,
      pesan: 'Pengaturan pembayaran berhasil disimpan.',
      data: terbaru,
    );
  }

  Future<PengaturanStruk> ambilAtauBuatPengaturanStruk({
    required String cabangId,
    required String ownerId,
  }) async {
    final ada = await _lokal.ambilPengaturanStruk(cabangId);
    if (ada != null) return ada;
    final baru = PengaturanStruk.bawaan(cabangId: cabangId, ownerId: ownerId);
    await _lokal.simpanPengaturanStruk(baru);
    return baru;
  }

  Future<HasilOperasi> simpanPengaturanStruk(PengaturanStruk pengaturan) async {
    final terbaru = pengaturan.salinDengan(
      diperbaruiPada: DateTime.now().toIso8601String(),
    );
    await _lokal.simpanPengaturanStruk(terbaru);
    await _kirimAtauAntre(
      tabel: 'pengaturan_struk',
      aksi: 'upsert',
      dataId: terbaru.cabangId,
      payloadRemote: terbaru.keMapRemote(),
    );
    return HasilOperasi(
      sukses: true,
      pesan: 'Pengaturan struk berhasil disimpan.',
      data: terbaru,
    );
  }

  // =========================================================
  // NOTIFIKASI
  // =========================================================

  Future<void> tambahNotifikasi({
    required String ownerId,
    String? brandId,
    String? cabangId,
    required String targetPeran,
    required String judul,
    required String pesan,
    String tipe = 'info',
  }) async {
    final notif = NotifikasiApp(
      id: UtilKeamanan.buatUuid(),
      ownerId: ownerId,
      brandId: brandId,
      cabangId: cabangId,
      targetPeran: targetPeran,
      judul: judul,
      pesan: pesan,
      tipe: tipe,
      dibuatPada: DateTime.now().toIso8601String(),
    );
    await _lokal.simpanNotifikasi(notif);
    await _kirimAtauAntre(
      tabel: 'notifikasi',
      aksi: 'upsert',
      dataId: notif.id,
      payloadRemote: notif.keMapRemote(),
    );
  }

  /// Menandai seluruh notifikasi peran terkait sebagai sudah dibaca di SQLite
  /// sekaligus menyinkronkan status `sudah_dibaca = true` ke Supabase (online/antrean)
  /// agar tidak muncul lagi sebagai belum dibaca setelah logout/login ulang.
  Future<void> tandaiSemuaNotifikasiDibaca({
    required String peran,
    String? cabangId,
  }) async {
    final belumDibaca = (await _lokal.ambilNotifikasi(
      peran: peran,
      cabangId: cabangId,
    ))
        .where((n) => !n.sudahDibaca)
        .toList();

    await _lokal.tandaiSemuaNotifikasiDibaca(peran);

    for (final n in belumDibaca) {
      await _kirimAtauAntre(
        tabel: 'notifikasi',
        aksi: 'update',
        dataId: n.id,
        payloadRemote: {'sudah_dibaca': true},
      );
    }
  }

  /// Menghapus daftar notifikasi terpilih di SQLite dan Supabase (online/antrean).
  Future<void> hapusNotifikasi(List<String> ids) async {
    if (ids.isEmpty) return;
    await _lokal.hapusNotifikasiBerdasarkanIds(ids);
    for (final id in ids) {
      await _kirimAtauAntre(
        tabel: 'notifikasi',
        aksi: 'delete',
        dataId: id,
        payloadRemote: {'id': id},
      );
    }
  }
}
