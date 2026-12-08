import 'dart:convert';

/// Opsi individual di dalam sebuah grup varian produk (misal: Dingin +Rp 2.000).
class OpsiVarian {
  const OpsiVarian({
    required this.nama,
    this.tambahanHarga = 0,
  });

  final String nama;
  final int tambahanHarga;

  factory OpsiVarian.dariMap(Map<String, dynamic> map) {
    return OpsiVarian(
      nama: (map['nama'] ?? '').toString(),
      tambahanHarga: (map['tambahan_harga'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> keMap() {
    return {
      'nama': nama,
      'tambahan_harga': tambahanHarga,
    };
  }
}

/// Grup varian/opsi kustom pada produk (misal: Suhu, Topping, Ukuran).
class GrupVarian {
  const GrupVarian({
    required this.namaGrup,
    this.pilihBanyak = false,
    this.wajib = false,
    required this.daftarOpsi,
  });

  final String namaGrup;
  final bool pilihBanyak;
  final bool wajib;
  final List<OpsiVarian> daftarOpsi;

  factory GrupVarian.dariMap(Map<String, dynamic> map) {
    final mentah = (map['daftar_opsi'] as List?) ?? [];
    return GrupVarian(
      namaGrup: (map['nama_grup'] ?? '').toString(),
      pilihBanyak: map['pilih_banyak'] == true,
      wajib: map['wajib'] == true,
      daftarOpsi: mentah
          .map((e) => OpsiVarian.dariMap(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }

  Map<String, dynamic> keMap() {
    return {
      'nama_grup': namaGrup,
      'pilih_banyak': pilihBanyak,
      'wajib': wajib,
      'daftar_opsi': daftarOpsi.map((e) => e.keMap()).toList(),
    };
  }
}

/// Model data Produk milik Brand tanpa sistem stok (menggunakan switch Tersedia/Habis).
class Produk {
  const Produk({
    required this.id,
    required this.brandId,
    required this.ownerId,
    required this.nama,
    required this.kategori,
    required this.hargaDasar,
    this.deskripsi = '',
    this.fotoBase64,
    this.tersedia = true,
    this.status = 'aktif', // 'aktif' | 'dihapus'
    this.daftarVarian = const [],
    this.cabangIds = const [],
    required this.dibuatPada,
    required this.diperbaruiPada,
  });

  final String id;
  final String brandId;
  final String ownerId;
  final String nama;
  final String kategori;
  final int hargaDasar;
  final String deskripsi;
  final String? fotoBase64;
  final bool tersedia;
  final String status;
  final List<GrupVarian> daftarVarian;
  final List<String> cabangIds;
  final String dibuatPada;
  final String diperbaruiPada;

  bool get punyaVarian => daftarVarian.isNotEmpty;
  bool get aktif => status == 'aktif';
  bool get punyaFoto => fotoBase64 != null && fotoBase64!.trim().isNotEmpty;

  static bool _konversiTersedia(dynamic nilai) {
    if (nilai == null) return true;
    if (nilai is bool) return nilai;
    if (nilai is num) return nilai != 0;
    final teks = nilai.toString().trim().toLowerCase();
    return teks == '1' || teks == 'true';
  }

  factory Produk.dariMap(Map<String, dynamic> map) {
    final varianMentah = map['varian_json'];
    List<GrupVarian> varian = [];
    try {
      if (varianMentah is String && varianMentah.trim().isNotEmpty) {
        final list = jsonDecode(varianMentah) as List;
        varian = list
            .map((e) => GrupVarian.dariMap(Map<String, dynamic>.from(e as Map)))
            .toList();
      } else if (varianMentah is List) {
        varian = varianMentah
            .map((e) => GrupVarian.dariMap(Map<String, dynamic>.from(e as Map)))
            .toList();
      }
    } catch (_) {}

    final cabangMentah = map['cabang_ids_json'] ?? map['cabang_ids'];
    List<String> listCabang = [];
    try {
      if (cabangMentah is String && cabangMentah.trim().isNotEmpty) {
        listCabang = (jsonDecode(cabangMentah) as List)
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList();
      } else if (cabangMentah is List) {
        listCabang = cabangMentah
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList();
      }
    } catch (_) {}

    return Produk(
      id: (map['id'] ?? '').toString().trim(),
      brandId: (map['brand_id'] ?? '').toString().trim(),
      ownerId: (map['owner_id'] ?? '').toString().trim(),
      nama: (map['nama'] ?? '').toString(),
      kategori: (map['kategori'] ?? 'Umum').toString(),
      hargaDasar: (map['harga_dasar'] as num?)?.toInt() ??
          int.tryParse((map['harga_dasar'] ?? '0').toString()) ??
          0,
      deskripsi: (map['deskripsi'] ?? '').toString(),
      fotoBase64: map['foto_base64'] as String?,
      tersedia: _konversiTersedia(map['tersedia']),
      status: (map['status'] ?? 'aktif').toString(),
      daftarVarian: varian,
      cabangIds: listCabang,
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
      'kategori': kategori,
      'harga_dasar': hargaDasar,
      'deskripsi': deskripsi,
      'foto_base64': fotoBase64,
      'tersedia': tersedia ? 1 : 0,
      'status': status,
      'varian_json': jsonEncode(daftarVarian.map((e) => e.keMap()).toList()),
      'cabang_ids_json': jsonEncode(cabangIds),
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
      'kategori': kategori,
      'harga_dasar': hargaDasar,
      'deskripsi': deskripsi,
      'foto_base64': fotoBase64,
      'tersedia': tersedia,
      'status': status,
      'varian_json': daftarVarian.map((e) => e.keMap()).toList(),
      'cabang_ids': cabangIds,
      'dibuat_pada': dibuatPada,
      'diperbarui_pada': diperbaruiPada,
    };
  }

  Produk salinDengan({
    String? nama,
    String? kategori,
    int? hargaDasar,
    String? deskripsi,
    String? fotoBase64,
    bool hapusFoto = false,
    bool? tersedia,
    String? status,
    List<GrupVarian>? daftarVarian,
    List<String>? cabangIds,
    String? diperbaruiPada,
  }) {
    return Produk(
      id: id,
      brandId: brandId,
      ownerId: ownerId,
      nama: nama ?? this.nama,
      kategori: kategori ?? this.kategori,
      hargaDasar: hargaDasar ?? this.hargaDasar,
      deskripsi: deskripsi ?? this.deskripsi,
      fotoBase64: hapusFoto ? null : (fotoBase64 ?? this.fotoBase64),
      tersedia: tersedia ?? this.tersedia,
      status: status ?? this.status,
      daftarVarian: daftarVarian ?? this.daftarVarian,
      cabangIds: cabangIds ?? this.cabangIds,
      dibuatPada: dibuatPada,
      diperbaruiPada: diperbaruiPada ?? this.diperbaruiPada,
    );
  }
}
