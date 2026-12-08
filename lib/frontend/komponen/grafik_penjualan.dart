import 'package:flutter/material.dart';

import '../../backend/layanan/layanan_kasir.dart';
import '../../backend/layanan/util_keamanan.dart';
import '../../config/tema_aplikasi.dart';

/// Grafik tren penjualan interaktif dengan widget bawaan Flutter (tanpa package eksternal).
class GrafikPenjualan extends StatelessWidget {
  const GrafikPenjualan({
    super.key,
    required this.titikGrafik,
  });

  final List<TitikGrafik> titikGrafik;

  @override
  Widget build(BuildContext context) {
    final temaGelap = Theme.of(context).brightness == Brightness.dark;
    final warnaBar =
        temaGelap ? const Color(0xFF60A5FA) : TemaAplikasi.biruUtama;
    final warnaLatarBar =
        temaGelap ? const Color(0xFF1E293B) : const Color(0xFFEFF6FF);
    final teksSekunder = temaGelap
        ? TemaAplikasi.teksSekunderGelap
        : TemaAplikasi.teksSekunderTerang;

    if (titikGrafik.isEmpty) {
      return const SizedBox(
        height: 140,
        child: Center(child: Text('Belum ada data grafik.')),
      );
    }

    final nilaiMaks = titikGrafik.fold<int>(
      0,
      (maks, item) => item.nilai > maks ? item.nilai : maks,
    );

    return SizedBox(
      height: 176,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: titikGrafik.map((titik) {
          final rasio = nilaiMaks > 0 ? (titik.nilai / nilaiMaks) : 0.0;
          final tinggiBar = (rasio * 108).clamp(titik.nilai > 0 ? 8.0 : 4.0, 108.0);

          return Expanded(
            child: Tooltip(
              message:
                  '${titik.label}: ${UtilKeamanan.formatRupiah(titik.nilai)}',
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (titik.nilai > 0)
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          _ringkasAngka(titik.nilai),
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: warnaBar,
                          ),
                        ),
                      ),
                    const SizedBox(height: 4),
                    Container(
                      height: 112,
                      alignment: Alignment.bottomCenter,
                      decoration: BoxDecoration(
                        color: warnaLatarBar,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 280),
                        curve: Curves.easeOut,
                        width: double.infinity,
                        height: tinggiBar,
                        decoration: BoxDecoration(
                          color: titik.nilai > 0
                              ? warnaBar
                              : warnaBar.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      titik.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: teksSekunder,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  String _ringkasAngka(int nilai) {
    if (nilai >= 1000000) {
      return '${(nilai / 1000000).toStringAsFixed(1)}jt';
    }
    if (nilai >= 1000) {
      return '${(nilai / 1000).round()}rb';
    }
    return '$nilai';
  }
}
