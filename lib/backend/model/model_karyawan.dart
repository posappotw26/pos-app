/// Model data Karyawan/Staff per Cabang.
/// Kuota per cabang: maksimal 3 Aktif dan 2 Cuti.
class Karyawan {
  const Karyawan({
    required this.id,
    required this.cabangId,
    required this.brandId,
    required this.ownerId,
    required this.nama,
    this.email = '',
    required this.pinHash,
    this.status = 'aktif', // 'aktif' | 'cuti' | 'dihapus'
    required this.dibuatPada,
    required this.diperbaruiPada,
  });

  final String id;
  final String cabangId;
  final String brandId;
  final String ownerId;
  final String nama;
  final String email;
  final String pinHash;
  final String status;
  final String dibuatPada;
  final String diperbaruiPada;

  bool get aktif => status == 'aktif';
  bool get cuti => status == 'cuti';

  factory Karyawan.dariMap(Map<String, dynamic> map) {
    return Karyawan(
      id: (map['id'] ?? '').toString(),
      cabangId: (map['cabang_id'] ?? '').toString(),
      brandId: (map['brand_id'] ?? '').toString(),
      ownerId: (map['owner_id'] ?? '').toString(),
      nama: (map['nama'] ?? '').toString(),
      email: (map['email'] ?? '').toString(),
      pinHash: (map['pin_hash'] ?? '').toString(),
      status: (map['status'] ?? 'aktif').toString(),
      dibuatPada:
          (map['dibuat_pada'] ?? DateTime.now().toIso8601String()).toString(),
      diperbaruiPada:
          (map['diperbarui_pada'] ?? DateTime.now().toIso8601String())
              .toString(),
    );
  }

  Map<String, dynamic> keMap() {
    return {
      'id': id,
      'cabang_id': cabangId,
      'brand_id': brandId,
      'owner_id': ownerId,
      'nama': nama,
      'email': email,
      'pin_hash': pinHash,
      'status': status,
      'dibuat_pada': dibuatPada,
      'diperbarui_pada': diperbaruiPada,
    };
  }

  Karyawan salinDengan({
    String? nama,
    String? email,
    String? pinHash,
    String? status,
    String? diperbaruiPada,
  }) {
    return Karyawan(
      id: id,
      cabangId: cabangId,
      brandId: brandId,
      ownerId: ownerId,
      nama: nama ?? this.nama,
      email: email ?? this.email,
      pinHash: pinHash ?? this.pinHash,
      status: status ?? this.status,
      dibuatPada: dibuatPada,
      diperbaruiPada: diperbaruiPada ?? this.diperbaruiPada,
    );
  }
}
