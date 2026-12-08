/// Model data Brand milik Owner (maksimal 3 Brand per Owner).
class Brand {
  const Brand({
    required this.id,
    required this.ownerId,
    required this.nama,
    required this.kategori,
    this.status = 'aktif',
    this.sudahTersinkron = false,
    required this.dibuatPada,
    required this.diperbaruiPada,
  });

  final String id;
  final String ownerId;
  final String nama;
  final String kategori;
  final String status; // 'aktif' | 'dihapus'
  final bool sudahTersinkron;
  final String dibuatPada;
  final String diperbaruiPada;

  bool get aktif => status == 'aktif';

  factory Brand.dariMap(Map<String, dynamic> map) {
    return Brand(
      id: (map['id'] ?? '').toString(),
      ownerId: (map['owner_id'] ?? '').toString(),
      nama: (map['nama'] ?? '').toString(),
      kategori: (map['kategori'] ?? 'Lainnya').toString(),
      status: (map['status'] ?? 'aktif').toString(),
      sudahTersinkron:
          map['sudah_tersinkron'] == 1 || map['sudah_tersinkron'] == true,
      dibuatPada:
          (map['dibuat_pada'] ?? DateTime.now().toIso8601String()).toString(),
      diperbaruiPada:
          (map['diperbarui_pada'] ?? DateTime.now().toIso8601String())
              .toString(),
    );
  }

  Map<String, dynamic> keMapLokal() {
    return {
      'id': id,
      'owner_id': ownerId,
      'nama': nama,
      'kategori': kategori,
      'status': status,
      'sudah_tersinkron': sudahTersinkron ? 1 : 0,
      'dibuat_pada': dibuatPada,
      'diperbarui_pada': diperbaruiPada,
    };
  }

  Map<String, dynamic> keMapRemote() {
    return {
      'id': id,
      'owner_id': ownerId,
      'nama': nama,
      'kategori': kategori,
      'status': status,
      'dibuat_pada': dibuatPada,
      'diperbarui_pada': diperbaruiPada,
    };
  }

  Brand salinDengan({
    String? nama,
    String? kategori,
    String? status,
    bool? sudahTersinkron,
    String? diperbaruiPada,
  }) {
    return Brand(
      id: id,
      ownerId: ownerId,
      nama: nama ?? this.nama,
      kategori: kategori ?? this.kategori,
      status: status ?? this.status,
      sudahTersinkron: sudahTersinkron ?? this.sudahTersinkron,
      dibuatPada: dibuatPada,
      diperbaruiPada: diperbaruiPada ?? this.diperbaruiPada,
    );
  }
}

/// Model data Cabang milik Brand (maksimal 5 Cabang per Brand).
class Cabang {
  const Cabang({
    required this.id,
    required this.brandId,
    required this.ownerId,
    required this.nama,
    required this.alamat,
    this.telepon = '',
    required this.kodeCabang,
    this.status = 'aktif', // 'aktif' | 'tutup' | 'dihapus'
    this.jumlahPerangkatAktif = 0,
    this.sudahTersinkron = false,
    this.kodeDiubahPada,
    required this.dibuatPada,
    required this.diperbaruiPada,
  });

  final String id;
  final String brandId;
  final String ownerId;
  final String nama;
  final String alamat;
  final String telepon;
  final String kodeCabang;
  final String status;
  final int jumlahPerangkatAktif;
  final bool sudahTersinkron;
  final String? kodeDiubahPada;
  final String dibuatPada;
  final String diperbaruiPada;

  bool get tidakDihapus => status != 'dihapus';
  bool get aktifOperasional => status == 'aktif';

  factory Cabang.dariMap(Map<String, dynamic> map) {
    return Cabang(
      id: (map['id'] ?? '').toString(),
      brandId: (map['brand_id'] ?? '').toString(),
      ownerId: (map['owner_id'] ?? '').toString(),
      nama: (map['nama'] ?? '').toString(),
      alamat: (map['alamat'] ?? '').toString(),
      telepon: (map['telepon'] ?? '').toString(),
      kodeCabang: (map['kode_cabang'] ?? '').toString(),
      status: (map['status'] ?? 'aktif').toString(),
      jumlahPerangkatAktif: (map['jumlah_perangkat_aktif'] as int?) ?? 0,
      sudahTersinkron:
          map['sudah_tersinkron'] == 1 || map['sudah_tersinkron'] == true,
      kodeDiubahPada: map['kode_diubah_pada'] as String?,
      dibuatPada:
          (map['dibuat_pada'] ?? DateTime.now().toIso8601String()).toString(),
      diperbaruiPada:
          (map['diperbarui_pada'] ?? DateTime.now().toIso8601String())
              .toString(),
    );
  }

  Map<String, dynamic> keMapLokal() {
    return {
      'id': id,
      'brand_id': brandId,
      'owner_id': ownerId,
      'nama': nama,
      'alamat': alamat,
      'telepon': telepon,
      'kode_cabang': kodeCabang,
      'status': status,
      'jumlah_perangkat_aktif': jumlahPerangkatAktif,
      'sudah_tersinkron': sudahTersinkron ? 1 : 0,
      'kode_diubah_pada': kodeDiubahPada,
      'dibuat_pada': dibuatPada,
      'diperbarui_pada': diperbaruiPada,
    };
  }

  Map<String, dynamic> keMapRemote() {
    return {
      'id': id,
      'brand_id': brandId,
      'owner_id': ownerId,
      'nama': nama,
      'alamat': alamat,
      'telepon': telepon,
      'kode_cabang': kodeCabang,
      'status': status,
      'kode_diubah_pada': kodeDiubahPada,
      'dibuat_pada': dibuatPada,
      'diperbarui_pada': diperbaruiPada,
    };
  }

  Cabang salinDengan({
    String? nama,
    String? alamat,
    String? telepon,
    String? kodeCabang,
    String? status,
    int? jumlahPerangkatAktif,
    bool? sudahTersinkron,
    String? kodeDiubahPada,
    String? diperbaruiPada,
  }) {
    return Cabang(
      id: id,
      brandId: brandId,
      ownerId: ownerId,
      nama: nama ?? this.nama,
      alamat: alamat ?? this.alamat,
      telepon: telepon ?? this.telepon,
      kodeCabang: kodeCabang ?? this.kodeCabang,
      status: status ?? this.status,
      jumlahPerangkatAktif: jumlahPerangkatAktif ?? this.jumlahPerangkatAktif,
      sudahTersinkron: sudahTersinkron ?? this.sudahTersinkron,
      kodeDiubahPada: kodeDiubahPada ?? this.kodeDiubahPada,
      dibuatPada: dibuatPada,
      diperbaruiPada: diperbaruiPada ?? this.diperbaruiPada,
    );
  }
}
