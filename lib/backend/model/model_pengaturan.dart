/// Pengaturan metode pembayaran per Cabang (Tunai & QRIS Statis -> Dinamis).
class PengaturanBayar {
  const PengaturanBayar({
    required this.cabangId,
    required this.ownerId,
    this.tunaiAktif = true,
    this.qrisAktif = false,
    this.qrisStatisPayload = '',
    this.namaMerchantQris = '',
    required this.diperbaruiPada,
  });

  final String cabangId;
  final String ownerId;
  final bool tunaiAktif;
  final bool qrisAktif;
  final String qrisStatisPayload;
  final String namaMerchantQris;
  final String diperbaruiPada;

  bool get qrisSiapPakai => qrisAktif && qrisStatisPayload.trim().isNotEmpty;

  factory PengaturanBayar.bawaan({
    required String cabangId,
    required String ownerId,
  }) {
    return PengaturanBayar(
      cabangId: cabangId,
      ownerId: ownerId,
      diperbaruiPada: DateTime.now().toIso8601String(),
    );
  }

  factory PengaturanBayar.dariMap(Map<String, dynamic> map) {
    return PengaturanBayar(
      cabangId: (map['cabang_id'] ?? '').toString(),
      ownerId: (map['owner_id'] ?? '').toString(),
      tunaiAktif: map['tunai_aktif'] == 1 || map['tunai_aktif'] == true,
      qrisAktif: map['qris_aktif'] == 1 || map['qris_aktif'] == true,
      qrisStatisPayload: (map['qris_statis_payload'] ?? '').toString(),
      namaMerchantQris: (map['nama_merchant_qris'] ?? '').toString(),
      diperbaruiPada:
          (map['diperbarui_pada'] ?? DateTime.now().toIso8601String())
              .toString(),
    );
  }

  Map<String, dynamic> keMapLokal() {
    return {
      'cabang_id': cabangId,
      'owner_id': ownerId,
      'tunai_aktif': tunaiAktif ? 1 : 0,
      'qris_aktif': qrisAktif ? 1 : 0,
      'qris_statis_payload': qrisStatisPayload,
      'nama_merchant_qris': namaMerchantQris,
      'diperbarui_pada': diperbaruiPada,
    };
  }

  Map<String, dynamic> keMapRemote() {
    return {
      'cabang_id': cabangId,
      'owner_id': ownerId,
      'tunai_aktif': tunaiAktif,
      'qris_aktif': qrisAktif,
      'qris_statis_payload': qrisStatisPayload,
      'nama_merchant_qris': namaMerchantQris,
      'diperbarui_pada': diperbaruiPada,
    };
  }

  PengaturanBayar salinDengan({
    bool? tunaiAktif,
    bool? qrisAktif,
    String? qrisStatisPayload,
    String? namaMerchantQris,
    String? diperbaruiPada,
  }) {
    return PengaturanBayar(
      cabangId: cabangId,
      ownerId: ownerId,
      tunaiAktif: tunaiAktif ?? this.tunaiAktif,
      qrisAktif: qrisAktif ?? this.qrisAktif,
      qrisStatisPayload: qrisStatisPayload ?? this.qrisStatisPayload,
      namaMerchantQris: namaMerchantQris ?? this.namaMerchantQris,
      diperbaruiPada: diperbaruiPada ?? this.diperbaruiPada,
    );
  }
}

/// Pengaturan tampilan struk & printer thermal per Cabang.
class PengaturanStruk {
  const PengaturanStruk({
    required this.cabangId,
    required this.ownerId,
    this.ukuranKertas = '58mm', // '58mm' | '80mm'
    this.autoPrint = false,
    this.tampilLogo = false,
    this.tampilAlamat = true,
    this.tampilTelepon = true,
    this.tampilNamaKasir = true,
    this.tampilFooter = true,
    this.pesanFooter = 'Terima kasih telah berbelanja!',
    this.namaPrinterTerakhir = '',
    required this.diperbaruiPada,
  });

  final String cabangId;
  final String ownerId;
  final String ukuranKertas;
  final bool autoPrint;
  final bool tampilLogo;
  final bool tampilAlamat;
  final bool tampilTelepon;
  final bool tampilNamaKasir;
  final bool tampilFooter;
  final String pesanFooter;
  final String namaPrinterTerakhir;
  final String diperbaruiPada;

  factory PengaturanStruk.bawaan({
    required String cabangId,
    required String ownerId,
  }) {
    return PengaturanStruk(
      cabangId: cabangId,
      ownerId: ownerId,
      diperbaruiPada: DateTime.now().toIso8601String(),
    );
  }

  factory PengaturanStruk.dariMap(Map<String, dynamic> map) {
    return PengaturanStruk(
      cabangId: (map['cabang_id'] ?? '').toString(),
      ownerId: (map['owner_id'] ?? '').toString(),
      ukuranKertas: (map['ukuran_kertas'] ?? '58mm').toString(),
      autoPrint: map['auto_print'] == 1 || map['auto_print'] == true,
      tampilLogo: map['tampil_logo'] == 1 || map['tampil_logo'] == true,
      tampilAlamat: map['tampil_alamat'] == 1 || map['tampil_alamat'] == true,
      tampilTelepon:
          map['tampil_telepon'] == 1 || map['tampil_telepon'] == true,
      tampilNamaKasir:
          map['tampil_nama_kasir'] == 1 || map['tampil_nama_kasir'] == true,
      tampilFooter: map['tampil_footer'] == 1 || map['tampil_footer'] == true,
      pesanFooter:
          (map['pesan_footer'] ?? 'Terima kasih telah berbelanja!').toString(),
      namaPrinterTerakhir: (map['nama_printer_terakhir'] ?? '').toString(),
      diperbaruiPada:
          (map['diperbarui_pada'] ?? DateTime.now().toIso8601String())
              .toString(),
    );
  }

  Map<String, dynamic> keMapLokal() {
    return {
      'cabang_id': cabangId,
      'owner_id': ownerId,
      'ukuran_kertas': ukuranKertas,
      'auto_print': autoPrint ? 1 : 0,
      'tampil_logo': tampilLogo ? 1 : 0,
      'tampil_alamat': tampilAlamat ? 1 : 0,
      'tampil_telepon': tampilTelepon ? 1 : 0,
      'tampil_nama_kasir': tampilNamaKasir ? 1 : 0,
      'tampil_footer': tampilFooter ? 1 : 0,
      'pesan_footer': pesanFooter,
      'nama_printer_terakhir': namaPrinterTerakhir,
      'diperbarui_pada': diperbaruiPada,
    };
  }

  Map<String, dynamic> keMapRemote() {
    return {
      'cabang_id': cabangId,
      'owner_id': ownerId,
      'ukuran_kertas': ukuranKertas,
      'auto_print': autoPrint,
      'tampil_logo': tampilLogo,
      'tampil_alamat': tampilAlamat,
      'tampil_telepon': tampilTelepon,
      'tampil_nama_kasir': tampilNamaKasir,
      'tampil_footer': tampilFooter,
      'pesan_footer': pesanFooter,
      'diperbarui_pada': diperbaruiPada,
    };
  }

  PengaturanStruk salinDengan({
    String? ukuranKertas,
    bool? autoPrint,
    bool? tampilLogo,
    bool? tampilAlamat,
    bool? tampilTelepon,
    bool? tampilNamaKasir,
    bool? tampilFooter,
    String? pesanFooter,
    String? namaPrinterTerakhir,
    String? diperbaruiPada,
  }) {
    return PengaturanStruk(
      cabangId: cabangId,
      ownerId: ownerId,
      ukuranKertas: ukuranKertas ?? this.ukuranKertas,
      autoPrint: autoPrint ?? this.autoPrint,
      tampilLogo: tampilLogo ?? this.tampilLogo,
      tampilAlamat: tampilAlamat ?? this.tampilAlamat,
      tampilTelepon: tampilTelepon ?? this.tampilTelepon,
      tampilNamaKasir: tampilNamaKasir ?? this.tampilNamaKasir,
      tampilFooter: tampilFooter ?? this.tampilFooter,
      pesanFooter: pesanFooter ?? this.pesanFooter,
      namaPrinterTerakhir: namaPrinterTerakhir ?? this.namaPrinterTerakhir,
      diperbaruiPada: diperbaruiPada ?? this.diperbaruiPada,
    );
  }
}

/// Model Notifikasi untuk Owner (filter Semua/Brand/Cabang) maupun Staff (khusus cabang).
class NotifikasiApp {
  const NotifikasiApp({
    required this.id,
    required this.ownerId,
    this.brandId,
    this.cabangId,
    required this.targetPeran, // 'owner' | 'staff' | 'semua'
    required this.judul,
    required this.pesan,
    this.tipe = 'info', // 'info' | 'transaksi' | 'minta_kode' | 'peringatan'
    this.sudahDibaca = false,
    required this.dibuatPada,
  });

  final String id;
  final String ownerId;
  final String? brandId;
  final String? cabangId;
  final String targetPeran;
  final String judul;
  final String pesan;
  final String tipe;
  final bool sudahDibaca;
  final String dibuatPada;

  factory NotifikasiApp.dariMap(Map<String, dynamic> map) {
    return NotifikasiApp(
      id: (map['id'] ?? '').toString(),
      ownerId: (map['owner_id'] ?? '').toString(),
      brandId: map['brand_id'] as String?,
      cabangId: map['cabang_id'] as String?,
      targetPeran: (map['target_peran'] ?? 'owner').toString(),
      judul: (map['judul'] ?? '').toString(),
      pesan: (map['pesan'] ?? '').toString(),
      tipe: (map['tipe'] ?? 'info').toString(),
      sudahDibaca: map['sudah_dibaca'] == 1 || map['sudah_dibaca'] == true,
      dibuatPada:
          (map['dibuat_pada'] ?? DateTime.now().toIso8601String()).toString(),
    );
  }

  Map<String, dynamic> keMapLokal() {
    return {
      'id': id,
      'owner_id': ownerId,
      'brand_id': brandId,
      'cabang_id': cabangId,
      'target_peran': targetPeran,
      'judul': judul,
      'pesan': pesan,
      'tipe': tipe,
      'sudah_dibaca': sudahDibaca ? 1 : 0,
      'dibuat_pada': dibuatPada,
    };
  }

  Map<String, dynamic> keMapRemote() {
    return {
      'id': id,
      'owner_id': ownerId,
      'brand_id': brandId,
      'cabang_id': cabangId,
      'target_peran': targetPeran,
      'judul': judul,
      'pesan': pesan,
      'tipe': tipe,
      'sudah_dibaca': sudahDibaca,
      'dibuat_pada': dibuatPada,
    };
  }
}
