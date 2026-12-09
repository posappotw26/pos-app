import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../backend/layanan/util_keamanan.dart';
import '../../backend/layanan/util_qris.dart';

/// Widget tampilan QRIS Statis seragam.
/// Jika data berupa gambar (awalan IMG_BASE64:), tampilkan gambarnya langsung.
/// Jika data lama berupa teks payload QRIS, tetap dirender sebagai QR code.
class TampilanQris extends StatelessWidget {
  const TampilanQris({
    super.key,
    required this.data,
    required this.size,
    this.latar = Colors.white,
  });

  final String data;
  final double size;
  final Color latar;

  @override
  Widget build(BuildContext context) {
    final bersih = data.trim();
    if (bersih.isEmpty) {
      return SizedBox(
        width: size,
        height: size,
        child: const Center(child: Text('QRIS belum diatur')),
      );
    }

    if (UtilQris.apakahGambarQris(bersih)) {
      final bytes = UtilKeamanan.decodeBase64Tercache(
        UtilQris.ekstrakBase64GambarQris(bersih),
      );
      if (bytes != null) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.memory(
            bytes,
            width: size,
            height: size,
            fit: BoxFit.contain,
            gaplessPlayback: true,
          ),
        );
      }
      return SizedBox(
        width: size,
        height: size,
        child: const Center(child: Text('Gambar QRIS rusak')),
      );
    }

    return QrImageView(
      data: bersih,
      size: size,
      backgroundColor: latar,
    );
  }
}
