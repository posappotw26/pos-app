import 'dart:convert';

/// Model data Promo/Diskon yang dibuat Owner dan dipilih oleh Kasir.
class Diskon {
  const Diskon({
    required this.id,
    required this.brandId,
    required this.ownerId,
    required this.nama,
    required this.tipe, // 'persen' | 'nominal'
    required this.nilai,
    this.minimalBelanja = 0,
    this.maksimalPotongan = 0, // 0 = tanpa batas maksimal
    this.aktif = true,
    this.status = 'aktif', // 'aktif' | 'dihapus'
    this.cabangIds = const [],
    required this.dibuatPada,
    required this.diperbaruiPada,
  });

  final String id;
  final String brandId;
  final String ownerId;
  final String nama;
  final String tipe;
  final int nilai;
  final int minimalBelanja;
  final int maksimalPotongan;
  final bool aktif;
  final String status;
  final List<String> cabangIds;
  final String dibuatPada;
  final String diperbaruiPada;

  bool get apakahPersen => tipe == 'persen';

  /// Menghitung besaran potongan rupiah berdasarkan subtotal, minimal belanja,
  /// dan batas maksimal potongan (khusus diskon persen).
  int hitungPotongan(int subtotal) {
    if (!aktif || subtotal < minimalBelanja) return 0;
    if (apakahPersen) {
      final persen = nilai.clamp(0, 100);
      int potongan = ((subtotal * persen) / 100).round();
      if (maksimalPotongan > 0 && potongan > maksimalPotongan) {
        potongan = maksimalPotongan;
      }
      return potongan > subtotal ? subtotal : potongan;
    }
    return nilai > subtotal ? subtotal : nilai;
  }

  factory Diskon.dariMap(Map<String, dynamic> map) {
    final cabangMentah = map['cabang_ids_json'] ?? map['cabang_ids'];
    List<String> listCabang = [];
    if (cabangMentah is String && cabangMentah.isNotEmpty) {
      listCabang = (jsonDecode(cabangMentah) as List)
          .map((e) => e.toString())
          .toList();
    } else if (cabangMentah is List) {
      listCabang = cabangMentah.map((e) => e.toString()).toList();
    }

    return Diskon(
      id: (map['id'] ?? '').toString(),
      brandId: (map['brand_id'] ?? '').toString(),
      ownerId: (map['owner_id'] ?? '').toString(),
      nama: (map['nama'] ?? '').toString(),
      tipe: (map['tipe'] ?? 'persen').toString(),
      nilai: (map['nilai'] as num?)?.toInt() ?? 0,
      minimalBelanja: (map['minimal_belanja'] as num?)?.toInt() ?? 0,
      maksimalPotongan: (map['maksimal_potongan'] as num?)?.toInt() ?? 0,
      aktif: map['aktif'] == 1 || map['aktif'] == true,
      status: (map['status'] ?? 'aktif').toString(),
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
      'tipe': tipe,
      'nilai': nilai,
      'minimal_belanja': minimalBelanja,
      'maksimal_potongan': maksimalPotongan,
      'aktif': aktif ? 1 : 0,
      'status': status,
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
      'tipe': tipe,
      'nilai': nilai,
      'minimal_belanja': minimalBelanja,
      'maksimal_potongan': maksimalPotongan,
      'aktif': aktif,
      'status': status,
      'cabang_ids': cabangIds,
      'dibuat_pada': dibuatPada,
      'diperbarui_pada': diperbaruiPada,
    };
  }

  Diskon salinDengan({
    String? nama,
    String? tipe,
    int? nilai,
    int? minimalBelanja,
    int? maksimalPotongan,
    bool? aktif,
    String? status,
    List<String>? cabangIds,
    String? diperbaruiPada,
  }) {
    return Diskon(
      id: id,
      brandId: brandId,
      ownerId: ownerId,
      nama: nama ?? this.nama,
      tipe: tipe ?? this.tipe,
      nilai: nilai ?? this.nilai,
      minimalBelanja: minimalBelanja ?? this.minimalBelanja,
      maksimalPotongan: maksimalPotongan ?? this.maksimalPotongan,
      aktif: aktif ?? this.aktif,
      status: status ?? this.status,
      cabangIds: cabangIds ?? this.cabangIds,
      dibuatPada: dibuatPada,
      diperbaruiPada: diperbaruiPada ?? this.diperbaruiPada,
    );
  }
}
