import 'dart:convert';

/// Item produk yang masuk ke keranjang atau tercatat dalam transaksi.
class ItemKeranjang {
  const ItemKeranjang({
    required this.kunciUnik,
    required this.produkId,
    required this.namaProduk,
    required this.hargaSatuan,
    this.varianTerpilih = const [],
    this.tambahanHarga = 0,
    required this.jumlah,
  });

  final String kunciUnik;
  final String produkId;
  final String namaProduk;
  final int hargaSatuan;
  final List<String> varianTerpilih;
  final int tambahanHarga;
  final int jumlah;

  int get hargaPerItem => hargaSatuan + tambahanHarga;
  int get subtotal => hargaPerItem * jumlah;

  String get ringkasanVarian => varianTerpilih.join(', ');

  factory ItemKeranjang.dariMap(Map<String, dynamic> map) {
    final varian = (map['varian_terpilih'] as List?) ?? [];
    return ItemKeranjang(
      kunciUnik: (map['kunci_unik'] ?? '').toString(),
      produkId: (map['produk_id'] ?? '').toString(),
      namaProduk: (map['nama_produk'] ?? '').toString(),
      hargaSatuan: (map['harga_satuan'] as num?)?.toInt() ?? 0,
      varianTerpilih: varian.map((e) => e.toString()).toList(),
      tambahanHarga: (map['tambahan_harga'] as num?)?.toInt() ?? 0,
      jumlah: (map['jumlah'] as num?)?.toInt() ?? 1,
    );
  }

  Map<String, dynamic> keMap() {
    return {
      'kunci_unik': kunciUnik,
      'produk_id': produkId,
      'nama_produk': namaProduk,
      'harga_satuan': hargaSatuan,
      'varian_terpilih': varianTerpilih,
      'tambahan_harga': tambahanHarga,
      'jumlah': jumlah,
    };
  }

  ItemKeranjang salinDengan({int? jumlah}) {
    return ItemKeranjang(
      kunciUnik: kunciUnik,
      produkId: produkId,
      namaProduk: namaProduk,
      hargaSatuan: hargaSatuan,
      varianTerpilih: varianTerpilih,
      tambahanHarga: tambahanHarga,
      jumlah: jumlah ?? this.jumlah,
    );
  }
}

/// Model Pesanan Tertunda (Pending Order) di Mesin Kasir.
class PesananPending {
  const PesananPending({
    required this.id,
    required this.cabangId,
    required this.label,
    required this.daftarItem,
    this.diskonId,
    required this.dibuatPada,
  });

  final String id;
  final String cabangId;
  final String label;
  final List<ItemKeranjang> daftarItem;
  final String? diskonId;
  final String dibuatPada;

  int get totalItem =>
      daftarItem.fold(0, (acc, item) => acc + item.jumlah);

  int get subtotal =>
      daftarItem.fold(0, (acc, item) => acc + item.subtotal);

  factory PesananPending.dariMap(Map<String, dynamic> map) {
    final raw = map['items_json'];
    final list = raw is String ? (jsonDecode(raw) as List) : (raw as List);
    return PesananPending(
      id: (map['id'] ?? '').toString(),
      cabangId: (map['cabang_id'] ?? '').toString(),
      label: (map['label'] ?? 'Pesanan').toString(),
      daftarItem: list
          .map((e) => ItemKeranjang.dariMap(Map<String, dynamic>.from(e as Map)))
          .toList(),
      diskonId: map['diskon_id'] as String?,
      dibuatPada:
          (map['dibuat_pada'] ?? DateTime.now().toIso8601String()).toString(),
    );
  }

  Map<String, dynamic> keMapLokal() {
    return {
      'id': id,
      'cabang_id': cabangId,
      'label': label,
      'items_json': jsonEncode(daftarItem.map((e) => e.keMap()).toList()),
      'diskon_id': diskonId,
      'dibuat_pada': dibuatPada,
    };
  }
}

/// Model Transaksi Penjualan (Offline-First).
class Transaksi {
  const Transaksi({
    required this.id,
    required this.nomorStruk,
    required this.brandId,
    required this.cabangId,
    required this.ownerId,
    this.shiftId,
    required this.namaKasir,
    required this.peranKasir, // 'owner' | 'staff'
    required this.daftarItem,
    required this.subtotal,
    this.namaDiskon,
    this.potonganDiskon = 0,
    required this.totalBayar,
    required this.metodeBayar, // 'tunai' | 'qris'
    required this.uangDiterima,
    required this.kembalian,
    this.status = 'selesai', // 'selesai' | 'void'
    this.alasanVoid,
    this.sudahTersinkron = false,
    required this.dibuatPada,
  });

  final String id;
  final String nomorStruk;
  final String brandId;
  final String cabangId;
  final String ownerId;
  final String? shiftId;
  final String namaKasir;
  final String peranKasir;
  final List<ItemKeranjang> daftarItem;
  final int subtotal;
  final String? namaDiskon;
  final int potonganDiskon;
  final int totalBayar;
  final String metodeBayar;
  final int uangDiterima;
  final int kembalian;
  final String status;
  final String? alasanVoid;
  final bool sudahTersinkron;
  final String dibuatPada;

  bool get apakahVoid => status == 'void';

  /// Sesuai spesifikasi: Cetak Ulang Struk dibatasi maksimal 7 hari ke belakang.
  bool get bisaCetakUlang {
    final dt = DateTime.tryParse(dibuatPada);
    if (dt == null) return false;
    return DateTime.now().difference(dt).inDays <= 7;
  }

  factory Transaksi.dariMap(Map<String, dynamic> map) {
    final raw = map['items_json'];
    List<ItemKeranjang> items = [];
    if (raw is String && raw.isNotEmpty) {
      items = (jsonDecode(raw) as List)
          .map((e) => ItemKeranjang.dariMap(Map<String, dynamic>.from(e as Map)))
          .toList();
    } else if (raw is List) {
      items = raw
          .map((e) => ItemKeranjang.dariMap(Map<String, dynamic>.from(e as Map)))
          .toList();
    }

    return Transaksi(
      id: (map['id'] ?? '').toString(),
      nomorStruk: (map['nomor_struk'] ?? '').toString(),
      brandId: (map['brand_id'] ?? '').toString(),
      cabangId: (map['cabang_id'] ?? '').toString(),
      ownerId: (map['owner_id'] ?? '').toString(),
      shiftId: map['shift_id'] as String?,
      namaKasir: (map['nama_kasir'] ?? '').toString(),
      peranKasir: (map['peran_kasir'] ?? 'owner').toString(),
      daftarItem: items,
      subtotal: (map['subtotal'] as num?)?.toInt() ?? 0,
      namaDiskon: map['nama_diskon'] as String?,
      potonganDiskon: (map['potongan_diskon'] as num?)?.toInt() ?? 0,
      totalBayar: (map['total_bayar'] as num?)?.toInt() ?? 0,
      metodeBayar: (map['metode_bayar'] ?? 'tunai').toString(),
      uangDiterima: (map['uang_diterima'] as num?)?.toInt() ?? 0,
      kembalian: (map['kembalian'] as num?)?.toInt() ?? 0,
      status: (map['status'] ?? 'selesai').toString(),
      alasanVoid: map['alasan_void'] as String?,
      sudahTersinkron:
          map['sudah_tersinkron'] == 1 || map['sudah_tersinkron'] == true,
      dibuatPada:
          (map['dibuat_pada'] ?? DateTime.now().toIso8601String()).toString(),
    );
  }

  Map<String, dynamic> keMapLokal() {
    return {
      'id': id,
      'nomor_struk': nomorStruk,
      'brand_id': brandId,
      'cabang_id': cabangId,
      'owner_id': ownerId,
      'shift_id': shiftId,
      'nama_kasir': namaKasir,
      'peran_kasir': peranKasir,
      'items_json': jsonEncode(daftarItem.map((e) => e.keMap()).toList()),
      'subtotal': subtotal,
      'nama_diskon': namaDiskon,
      'potongan_diskon': potonganDiskon,
      'total_bayar': totalBayar,
      'metode_bayar': metodeBayar,
      'uang_diterima': uangDiterima,
      'kembalian': kembalian,
      'status': status,
      'alasan_void': alasanVoid,
      'sudah_tersinkron': sudahTersinkron ? 1 : 0,
      'dibuat_pada': dibuatPada,
    };
  }

  Map<String, dynamic> keMapRemote() {
    return {
      'id': id,
      'nomor_struk': nomorStruk,
      'brand_id': brandId,
      'cabang_id': cabangId,
      'owner_id': ownerId,
      'shift_id': shiftId,
      'nama_kasir': namaKasir,
      'peran_kasir': peranKasir,
      'items_json': daftarItem.map((e) => e.keMap()).toList(),
      'subtotal': subtotal,
      'nama_diskon': namaDiskon,
      'potongan_diskon': potonganDiskon,
      'total_bayar': totalBayar,
      'metode_bayar': metodeBayar,
      'uang_diterima': uangDiterima,
      'kembalian': kembalian,
      'status': status,
      'alasan_void': alasanVoid,
      'dibuat_pada': dibuatPada,
    };
  }

  Transaksi salinDengan({
    String? status,
    String? alasanVoid,
    bool? sudahTersinkron,
  }) {
    return Transaksi(
      id: id,
      nomorStruk: nomorStruk,
      brandId: brandId,
      cabangId: cabangId,
      ownerId: ownerId,
      shiftId: shiftId,
      namaKasir: namaKasir,
      peranKasir: peranKasir,
      daftarItem: daftarItem,
      subtotal: subtotal,
      namaDiskon: namaDiskon,
      potonganDiskon: potonganDiskon,
      totalBayar: totalBayar,
      metodeBayar: metodeBayar,
      uangDiterima: uangDiterima,
      kembalian: kembalian,
      status: status ?? this.status,
      alasanVoid: alasanVoid ?? this.alasanVoid,
      sudahTersinkron: sudahTersinkron ?? this.sudahTersinkron,
      dibuatPada: dibuatPada,
    );
  }
}

/// Model catatan Shift Kasir (Owner maupun Staff).
class ShiftKasir {
  const ShiftKasir({
    required this.id,
    required this.cabangId,
    required this.ownerId,
    this.karyawanId,
    required this.namaKasir,
    required this.peran, // 'owner' | 'staff'
    required this.waktuMulai,
    this.waktuSelesai,
    this.status = 'aktif', // 'aktif' | 'selesai'
  });

  final String id;
  final String cabangId;
  final String ownerId;
  final String? karyawanId;
  final String namaKasir;
  final String peran;
  final String waktuMulai;
  final String? waktuSelesai;
  final String status;

  bool get aktif => status == 'aktif';

  factory ShiftKasir.dariMap(Map<String, dynamic> map) {
    return ShiftKasir(
      id: (map['id'] ?? '').toString(),
      cabangId: (map['cabang_id'] ?? '').toString(),
      ownerId: (map['owner_id'] ?? '').toString(),
      karyawanId: map['karyawan_id'] as String?,
      namaKasir: (map['nama_kasir'] ?? '').toString(),
      peran: (map['peran'] ?? 'staff').toString(),
      waktuMulai:
          (map['waktu_mulai'] ?? DateTime.now().toIso8601String()).toString(),
      waktuSelesai: map['waktu_selesai'] as String?,
      status: (map['status'] ?? 'aktif').toString(),
    );
  }

  Map<String, dynamic> keMap() {
    return {
      'id': id,
      'cabang_id': cabangId,
      'owner_id': ownerId,
      'karyawan_id': karyawanId,
      'nama_kasir': namaKasir,
      'peran': peran,
      'waktu_mulai': waktuMulai,
      'waktu_selesai': waktuSelesai,
      'status': status,
    };
  }
}
