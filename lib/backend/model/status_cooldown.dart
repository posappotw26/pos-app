/// Model status keamanan percobaan PIN dan Progressive Cooldown.
/// Disimpan di SQLite agar tidak bisa diakali dengan menutup aplikasi atau Back.
class StatusCooldown {
  const StatusCooldown({
    required this.jumlahGagal,
    required this.waktuSelesaiMs,
  });

  static const StatusCooldown kosong = StatusCooldown(
    jumlahGagal: 0,
    waktuSelesaiMs: 0,
  );

  final int jumlahGagal;
  final int waktuSelesaiMs;

  /// Menghitung sisa detik cooldown dari waktu sekarang.
  int sisaDetik([DateTime? sekarang]) {
    final kiniMs = (sekarang ?? DateTime.now()).millisecondsSinceEpoch;
    final selisihMs = waktuSelesaiMs - kiniMs;
    if (selisihMs <= 0) return 0;
    return (selisihMs / 1000).ceil();
  }

  bool get sedangCooldown => sisaDetik() > 0;

  factory StatusCooldown.dariMap(Map<String, dynamic> map) {
    return StatusCooldown(
      jumlahGagal: (map['jumlah_gagal'] as int?) ?? 0,
      waktuSelesaiMs: (map['waktu_selesai_ms'] as int?) ?? 0,
    );
  }

  Map<String, dynamic> keMap(String kunci) {
    return {
      'kunci': kunci,
      'jumlah_gagal': jumlahGagal,
      'waktu_selesai_ms': waktuSelesaiMs,
    };
  }
}
