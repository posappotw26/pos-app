/// Model data profil Owner (Super Admin).
class ProfilOwner {
  const ProfilOwner({
    required this.id,
    required this.email,
    required this.nama,
    this.fotoUrl,
    this.pinHash,
    required this.dibuatPada,
    required this.diperbaruiPada,
  });

  final String id;
  final String email;
  final String nama;
  final String? fotoUrl;
  final String? pinHash;
  final String dibuatPada;
  final String diperbaruiPada;

  /// Menandakan apakah Owner sudah selesai membuat PIN 6 digit.
  bool get sudahAdaPin => pinHash != null && pinHash!.trim().isNotEmpty;

  factory ProfilOwner.dariMap(Map<String, dynamic> map) {
    return ProfilOwner(
      id: (map['id'] ?? '').toString(),
      email: (map['email'] ?? '').toString(),
      nama: (map['nama'] ?? '').toString(),
      fotoUrl: map['foto_url'] as String?,
      pinHash: map['pin_hash'] as String?,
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
      'email': email,
      'nama': nama,
      'foto_url': fotoUrl,
      'pin_hash': pinHash,
      'dibuat_pada': dibuatPada,
      'diperbarui_pada': diperbaruiPada,
    };
  }

  ProfilOwner salinDengan({
    String? nama,
    String? fotoUrl,
    String? pinHash,
    String? diperbaruiPada,
  }) {
    return ProfilOwner(
      id: id,
      email: email,
      nama: nama ?? this.nama,
      fotoUrl: fotoUrl ?? this.fotoUrl,
      pinHash: pinHash ?? this.pinHash,
      dibuatPada: dibuatPada,
      diperbaruiPada: diperbaruiPada ?? this.diperbaruiPada,
    );
  }
}
