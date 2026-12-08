import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// Utilitas keamanan hashing PIN, UUID, kode cabang, cache gambar, format rupiah, dan cek koneksi cepat.
class UtilKeamanan {
  UtilKeamanan._();

  static const String _garamGlobal = 'pos_app_pin_v1';
  static final Random _acak = Random.secure();

  // Cache hasil cek internet agar UI tidak pernah lag menunggu DNS lookup berulang
  static bool _statusOnlineTerakhir = true;
  static DateTime? _terakhirCekKoneksi;

  // Cache hasil decode Base64 foto agar scroll Grid/List tetap mulus 60fps
  static final Map<String, Uint8List> _cacheFoto = {};

  static bool get statusOnlineTerakhir => _statusOnlineTerakhir;

  /// Decode gambar base64 dengan cache memori ringan (maks 120 item).
  static Uint8List? decodeBase64Tercache(String? base64Teks) {
    if (base64Teks == null || base64Teks.trim().isEmpty) return null;
    final kunci = base64Teks.length > 48
        ? '${base64Teks.length}_${base64Teks.substring(0, 24)}_${base64Teks.substring(base64Teks.length - 16)}'
        : base64Teks;
    final ada = _cacheFoto[kunci];
    if (ada != null) return ada;

    try {
      final bytes = base64Decode(base64Teks);
      if (_cacheFoto.length >= 120) {
        _cacheFoto.remove(_cacheFoto.keys.first);
      }
      _cacheFoto[kunci] = bytes;
      return bytes;
    } catch (_) {
      return null;
    }
  }

  /// Menghasilkan hash SHA-256 deterministik dari PIN + ID pemilik.
  static String hashPin(String pin, String idPemilik) {
    final bahan = '$_garamGlobal:$idPemilik:${pin.trim()}';
    final bytes = utf8.encode(bahan);
    return sha256.convert(bytes).toString();
  }

  /// Memeriksa kecocokan PIN input dengan hash yang tersimpan.
  static bool verifikasiPin({
    required String pinInput,
    required String idPemilik,
    required String hashTersimpan,
  }) {
    final hashInput = hashPin(pinInput, idPemilik);
    return hashInput == hashTersimpan;
  }

  /// Menghasilkan UUID v4 acak secara lokal (offline-first).
  static String buatUuid() {
    final bytes = List<int>.generate(16, (_) => _acak.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    String hex(int b) => b.toRadixString(16).padLeft(2, '0');
    final s = bytes.map(hex).join();
    return '${s.substring(0, 8)}-${s.substring(8, 12)}-${s.substring(12, 16)}-${s.substring(16, 20)}-${s.substring(20)}';
  }

  /// Menghasilkan 6 karakter Kode Cabang (huruf kapital & angka tanpa karakter ambigu).
  static String buatKodeCabang() {
    const karakter = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    return List.generate(
      6,
      (_) => karakter[_acak.nextInt(karakter.length)],
    ).join();
  }

  /// Menghasilkan nomor struk ringkas unik (misal: POS-261208-4821).
  static String buatNomorStruk() {
    final kini = DateTime.now();
    final thn = (kini.year % 100).toString().padLeft(2, '0');
    final bln = kini.month.toString().padLeft(2, '0');
    final hri = kini.day.toString().padLeft(2, '0');
    final acak4 = (1000 + _acak.nextInt(9000)).toString();
    return 'POS-$thn$bln$hri-$acak4';
  }

  /// Memformat angka rupiah (misal: 45000 -> "Rp 45.000").
  static String formatRupiah(int nominal) {
    final negatif = nominal < 0;
    final teks = nominal.abs().toString();
    final buffer = StringBuffer();
    for (int i = 0; i < teks.length; i++) {
      final dariKanan = teks.length - i;
      buffer.write(teks[i]);
      if (dariKanan > 1 && dariKanan % 3 == 1) {
        buffer.write('.');
      }
    }
    return '${negatif ? "-Rp " : "Rp "}${buffer.toString()}';
  }

  /// Memformat ISO timestamp menjadi tampilan lokal ringkas (dd/MM/yyyy HH:mm).
  static String formatWaktu(String? iso) {
    if (iso == null || iso.isEmpty) return '-';
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return '-';
    final hri = dt.day.toString().padLeft(2, '0');
    final bln = dt.month.toString().padLeft(2, '0');
    final jam = dt.hour.toString().padLeft(2, '0');
    final mnt = dt.minute.toString().padLeft(2, '0');
    return '$hri/$bln/${dt.year} $jam:$mnt';
  }

  /// Mengecek apakah perangkat memiliki akses internet ke server (dengan cache 10 detik & timeout cepat 1.5s).
  static Future<bool> cekKoneksiInternet({bool paksaCek = false}) async {
    final kini = DateTime.now();
    if (!paksaCek &&
        _terakhirCekKoneksi != null &&
        kini.difference(_terakhirCekKoneksi!).inSeconds < 10) {
      return _statusOnlineTerakhir;
    }

    try {
      final hasil = await InternetAddress.lookup(
        'ahphkskehhzqwnrtajvy.supabase.co',
      ).timeout(const Duration(milliseconds: 1500));
      _statusOnlineTerakhir =
          hasil.isNotEmpty && hasil.first.rawAddress.isNotEmpty;
    } catch (_) {
      _statusOnlineTerakhir = false;
    }
    _terakhirCekKoneksi = kini;
    return _statusOnlineTerakhir;
  }
}
