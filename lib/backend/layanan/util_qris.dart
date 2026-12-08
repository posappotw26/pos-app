import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:mobile_scanner/mobile_scanner.dart' as ms;
import 'package:zxing2/qrcode.dart' as zx;

/// Hasil validasi payload QRIS Statis Merchant (standar EMVCo Indonesia).
class HasilValidasiQris {
  const HasilValidasiQris({
    required this.valid,
    this.namaMerchant = '',
    this.kotaMerchant = '',
    this.pesan = '',
  });

  final bool valid;
  final String namaMerchant;
  final String kotaMerchant;
  final String pesan;
}

/// Utilitas pembacaan QR dari gambar/galeri, validasi EMVCo QRIS Merchant,
/// dan konversi QRIS Statis -> Dinamis (lokal, 0 biaya admin).
class UtilQris {
  UtilQris._();

  /// Menghitung checksum CRC16-CCITT (polynomial 0x1021, initial 0xFFFF) atas UTF-8 bytes sesuai EMVCo.
  static String hitungCrc16(String input) {
    final bytes = utf8.encode(input);
    int crc = 0xFFFF;
    for (final b in bytes) {
      crc ^= (b & 0xFF) << 8;
      for (int j = 0; j < 8; j++) {
        if ((crc & 0x8000) != 0) {
          crc = ((crc << 1) ^ 0x1021) & 0xFFFF;
        } else {
          crc = (crc << 1) & 0xFFFF;
        }
      }
    }
    return crc.toRadixString(16).toUpperCase().padLeft(4, '0');
  }

  /// Mem-parsing string EMVCo menjadi daftar pasangan (tag, value) secara berurutan.
  static List<MapEntry<String, String>>? parseTlv(String payload) {
    final hasil = <MapEntry<String, String>>[];
    int indeks = 0;
    while (indeks < payload.length) {
      if (indeks + 4 > payload.length) return null;
      final tag = payload.substring(indeks, indeks + 2);
      final panjangTeks = payload.substring(indeks + 2, indeks + 4);
      final panjang = int.tryParse(panjangTeks);
      if (panjang == null || panjang < 0) return null;
      final awalNilai = indeks + 4;
      final akhirNilai = awalNilai + panjang;
      if (akhirNilai > payload.length) return null;
      final nilai = payload.substring(awalNilai, akhirNilai);
      hasil.add(MapEntry(tag, nilai));
      indeks = akhirNilai;
    }
    return hasil;
  }

  /// Memvalidasi apakah payload adalah QRIS Merchant Indonesia resmi (Bank / E-Wallet).
  /// Menolak QR pribadi (QR Minta / transfer perorangan MCC 4829) atau QR non-EMVCo.
  static HasilValidasiQris validasiQrisMerchant(String payloadMentah) {
    final payload = payloadMentah.trim();
    if (payload.isEmpty) {
      return const HasilValidasiQris(
        valid: false,
        pesan: 'Kode QRIS tidak boleh kosong.',
      );
    }

    if (!payload.startsWith('000201')) {
      return const HasilValidasiQris(
        valid: false,
        pesan:
            'Format ditolak. QR yang dipindai bukan QRIS pembayaran (harus berformat EMVCo 000201).',
      );
    }

    final tags = parseTlv(payload);
    if (tags == null || tags.isEmpty) {
      return const HasilValidasiQris(
        valid: false,
        pesan: 'Struktur data QRIS rusak atau terpotong.',
      );
    }

    final peta = {for (final e in tags) e.key: e.value};

    // Validasi CRC16 di akhir payload (tag 6304XXXX)
    if (!peta.containsKey('63') ||
        payload.length < 8 ||
        !payload
            .substring(payload.length - 8, payload.length - 4)
            .startsWith('6304')) {
      return const HasilValidasiQris(
        valid: false,
        pesan: 'Tag checksum CRC16 (6304) pada QRIS tidak valid.',
      );
    }

    final tanpaCrc = payload.substring(0, payload.length - 4);
    final crcAsli = peta['63']!.toUpperCase();
    final crcHitung = hitungCrc16(tanpaCrc);
    if (crcAsli != crcHitung) {
      return HasilValidasiQris(
        valid: false,
        pesan:
            'Validasi CRC16 gagal (terbaca $crcAsli, seharusnya $crcHitung). Pastikan foto QRIS jelas dan utuh.',
      );
    }

    // Validasi mata uang Rupiah (53 = 360 -> 5303360) dan negara Indonesia (58 = ID -> 5802ID)
    if (peta['53'] != '360') {
      return const HasilValidasiQris(
        valid: false,
        pesan: 'Mata uang QRIS wajib Rupiah Indonesia (5303360).',
      );
    }
    if ((peta['58'] ?? '').toUpperCase() != 'ID') {
      return const HasilValidasiQris(
        valid: false,
        pesan: 'Kode negara QRIS wajib Indonesia (5802ID).',
      );
    }

    // Validasi Merchant Account Information (tag 26..51), MCC (tag 52), & Nama Merchant (tag 59)
    final tagMerchant = tags.where((e) {
      final nomor = int.tryParse(e.key) ?? -1;
      return nomor >= 26 && nomor <= 51 && e.value.isNotEmpty;
    }).toList();

    final mcc = (peta['52'] ?? '').trim();
    final namaMerchant = (peta['59'] ?? '').trim();

    if (tagMerchant.isEmpty || mcc.length != 4 || namaMerchant.isEmpty) {
      return const HasilValidasiQris(
        valid: false,
        pesan:
            'QR ini bukan QRIS Merchant resmi (kemungkinan QR pribadi / QR Minta). Unggah QRIS Merchant dari Bank atau E-Wallet.',
      );
    }

    // MCC 4829 adalah kode transfer dana P2P perorangan (QR Minta), bukan Merchant pembayaran toko
    if (mcc == '4829') {
      return const HasilValidasiQris(
        valid: false,
        pesan:
            'QR Transfer / QR Minta pribadi tidak dapat digunakan. Harap gunakan QRIS Merchant resmi toko Anda.',
      );
    }

    return HasilValidasiQris(
      valid: true,
      namaMerchant: namaMerchant,
      kotaMerchant: (peta['60'] ?? '').trim(),
      pesan: 'QRIS Merchant resmi terverifikasi.',
    );
  }

  /// Menyisipkan nominal transaksi ke QRIS Statis menjadi QRIS Dinamis (hitung ulang CRC16).
  static String buatQrisDinamis({
    required String qrisStatis,
    required int nominalRupiah,
  }) {
    final bersih = qrisStatis.trim();
    final tags = parseTlv(bersih);
    if (tags == null || tags.isEmpty || nominalRupiah <= 0) {
      return bersih;
    }

    final buffer = StringBuffer();
    final nominalTeks = nominalRupiah.toString();
    final adaTag01 = tags.any((e) => e.key == '01');
    bool sudahSisipkanNominal = false;

    for (final entry in tags) {
      if (entry.key == '63') continue; // CRC lama dibuang, dihitung ulang di akhir
      if (entry.key == '54') continue; // Nominal lama dibuang

      String nilai = entry.value;
      // Ubah Point of Initiation Method dari Statis (11) ke Dinamis (12)
      if (entry.key == '01') {
        nilai = '12';
      }

      buffer.write(_formatTlv(entry.key, nilai));

      // Jika QRIS statis tidak memiliki tag 01, sisipkan 010212 tepat setelah tag 00
      if (entry.key == '00' && !adaTag01) {
        buffer.write(_formatTlv('01', '12'));
      }

      // Sisipkan tag 54 (Transaction Amount) tepat setelah tag 53 (Currency 360)
      if (entry.key == '53') {
        buffer.write(_formatTlv('54', nominalTeks));
        sudahSisipkanNominal = true;
      }
    }

    if (!sudahSisipkanNominal) {
      buffer.write(_formatTlv('54', nominalTeks));
    }

    final sebelumCrc = '${buffer.toString()}6304';
    final crcBaru = hitungCrc16(sebelumCrc);
    return '$sebelumCrc$crcBaru';
  }

  /// Membaca (decode) kode QR dari file gambar galeri.
  /// Menggunakan native MobileScanner (ML Kit) sebagai pembaca utama,
  /// disertai fallback decoder murni Dart (ZXing2) agar tetap berjalan 100% offline.
  static Future<String?> bacaQrDariFileGambar(String pathGambar) async {
    // 1. Coba melalui native MobileScanner ML Kit (sangat cepat & akurat untuk foto miring/berbingkai)
    final controller = ms.MobileScannerController(
      autoStart: false,
      formats: const [ms.BarcodeFormat.qrCode],
    );
    try {
      final hasilNative = await controller.analyzeImage(
        pathGambar,
        formats: const [ms.BarcodeFormat.qrCode],
      );
      if (hasilNative != null && hasilNative.barcodes.isNotEmpty) {
        for (final kode in hasilNative.barcodes) {
          final nilai = kode.rawValue?.trim();
          if (nilai != null && nilai.isNotEmpty) {
            return nilai;
          }
        }
      }
    } catch (_) {
      // Lanjut ke fallback pure-Dart ZXing2
    } finally {
      await controller.dispose();
    }

    // 2. Fallback pure-Dart ZXing2 di background isolate (bekerja offline tanpa Play Services)
    try {
      final bytes = await File(pathGambar).readAsBytes();
      return await compute(_decodeQrMurniDart, bytes);
    } catch (_) {
      return null;
    }
  }

  /// Mengompres foto produk dari galeri menjadi JPEG Base64 ringan (~10-20 KB) untuk SQLite & Supabase.
  static Future<String?> kompresFotoProdukBase64(String pathGambar) async {
    try {
      final bytes = await File(pathGambar).readAsBytes();
      return await compute(_prosesKompresFoto, bytes);
    } catch (_) {
      return null;
    }
  }

  /// Mengompres gambar QRIS Statis dari galeri agar tetap tajam di-scan namun ringan (~40-80 KB).
  /// Disimpan dengan awalan "IMG_BASE64:" agar bisa langsung dirender sebagai gambar QRIS statis.
  static Future<String?> kompresGambarQrisStatis(String pathGambar) async {
    try {
      final bytes = await File(pathGambar).readAsBytes();
      final hasil = await compute(_prosesKompresQris, bytes);
      return hasil == null ? null : 'IMG_BASE64:$hasil';
    } catch (_) {
      return null;
    }
  }

  /// Menandakan apakah payload QRIS cabang disimpan dalam bentuk gambar statis terkompresi.
  static bool apakahGambarQris(String payload) =>
      payload.startsWith('IMG_BASE64:') && payload.length > 20;

  static String ekstrakBase64GambarQris(String payload) =>
      payload.replaceFirst('IMG_BASE64:', '');

  static String _formatTlv(String tag, String nilai) {
    final panjang = nilai.length.toString().padLeft(2, '0');
    return '$tag$panjang$nilai';
  }

  /// Membuat contoh payload QRIS Merchant valid untuk simulasi/pengujian lokal.
  static String buatContohQrisDemo(String namaToko) {
    final nama = namaToko.trim().isEmpty
        ? 'TOKO POS APP'
        : namaToko.trim().toUpperCase().substring(
              0,
              namaToko.trim().length > 24 ? 24 : namaToko.trim().length,
            );
    final merchantInfo = _formatTlv('00', 'ID.CO.QRIS.WWW') +
        _formatTlv('01', '9360091431234567890') +
        _formatTlv('02', 'ID1020030040050') +
        _formatTlv('03', 'UMI');
    final isi = '${_formatTlv('00', '01')}'
        '${_formatTlv('01', '11')}'
        '${_formatTlv('26', merchantInfo)}'
        '${_formatTlv('52', '5812')}'
        '${_formatTlv('53', '360')}'
        '${_formatTlv('58', 'ID')}'
        '${_formatTlv('59', nama)}'
        '${_formatTlv('60', 'SURABAYA')}'
        '6304';
    return '$isi${hitungCrc16(isi)}';
  }
}

/// Fungsi top-level untuk decode QR menggunakan pure-Dart ZXing2 di background isolate.
String? _decodeQrMurniDart(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return null;

  // Perkecil jika resolusi foto terlalu besar agar cepat & tajam
  final gambar = decoded.width > 1100
      ? img.copyResize(decoded, width: 1100)
      : decoded;

  final kandidatGambar = <img.Image>[
    gambar,
    // Coba juga crop bagian tengah (berguna untuk cetakan poster QRIS berbingkai)
    if (gambar.width > 300 && gambar.height > 400)
      img.copyCrop(
        gambar,
        x: (gambar.width * 0.1).round(),
        y: (gambar.height * 0.15).round(),
        width: (gambar.width * 0.8).round(),
        height: (gambar.height * 0.7).round(),
      ),
  ];

  final reader = zx.QRCodeReader();
  final hints = zx.DecodeHints()..put(zx.DecodeHintType.tryHarder);

  for (final g in kandidatGambar) {
    final piksel = Int32List(g.width * g.height);
    int idx = 0;
    for (int y = 0; y < g.height; y++) {
      for (int x = 0; x < g.width; x++) {
        final p = g.getPixel(x, y);
        final r = p.r.toInt() & 0xFF;
        final gr = p.g.toInt() & 0xFF;
        final b = p.b.toInt() & 0xFF;
        piksel[idx++] = (0xFF << 24) | (r << 16) | (gr << 8) | b;
      }
    }

    final sumber = zx.RGBLuminanceSource(g.width, g.height, piksel);

    try {
      final bitmap = zx.BinaryBitmap(zx.HybridBinarizer(sumber));
      final res = reader.decode(bitmap, hints: hints);
      if (res.text.trim().isNotEmpty) return res.text.trim();
    } catch (_) {}

    try {
      final bitmap2 = zx.BinaryBitmap(zx.GlobalHistogramBinarizer(sumber));
      final res2 = reader.decode(bitmap2, hints: hints);
      if (res2.text.trim().isNotEmpty) return res2.text.trim();
    } catch (_) {}
  }

  return null;
}

/// Fungsi top-level untuk mengompres foto produk ke kotak 240x240 JPEG kualitas 72.
String? _prosesKompresFoto(Uint8List bytes) {
  final asli = img.decodeImage(bytes);
  if (asli == null) return null;
  final sisi = asli.width < asli.height ? asli.width : asli.height;
  final potong = img.copyCrop(
    asli,
    x: ((asli.width - sisi) / 2).round(),
    y: ((asli.height - sisi) / 2).round(),
    width: sisi,
    height: sisi,
  );
  final kecil = img.copyResize(potong, width: 240, height: 240);
  final jpg = img.encodeJpg(kecil, quality: 72);
  return base64Encode(jpg);
}

/// Mengompres gambar QRIS statis maksimal lebar 720px agar tajam & ringan.
String? _prosesKompresQris(Uint8List bytes) {
  final asli = img.decodeImage(bytes);
  if (asli == null) return null;
  final kecil =
      asli.width > 720 ? img.copyResize(asli, width: 720) : asli;
  final jpg = img.encodeJpg(kecil, quality: 82);
  return base64Encode(jpg);
}
