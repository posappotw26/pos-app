import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../config/config_aplikasi.dart';
import '../../config/tema_aplikasi.dart';

/// Latar belakang pola SVG berulang (seamless tile) yang adaptif tema terang/gelap.
/// Dipasang di halaman utama (Login, Dashboard Owner, Dashboard Staff) agar konten
/// dan kartu tetap nyaman dibaca dengan nuansa Flat Design 2.0.
class LatarPolaAplikasi extends StatelessWidget {
  const LatarPolaAplikasi({
    super.key,
    required this.anak,
    this.ukuranTile = 210,
  });

  final Widget anak;
  final double ukuranTile;

  @override
  Widget build(BuildContext context) {
    final temaGelap = Theme.of(context).brightness == Brightness.dark;
    final warnaPola = temaGelap
        ? Colors.white.withValues(alpha: 0.045)
        : TemaAplikasi.teksUtamaTerang.withValues(alpha: 0.045);

    return Stack(
      fit: StackFit.expand,
      children: [
        // Gradasi latar sangat halus agar layar tidak terasa datar.
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: temaGelap
                    ? const [Color(0xFF0D1117), Color(0xFF0A0A0A)]
                    : const [Color(0xFFF8FAFF), Color(0xFFEAF0FA)],
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: LayoutBuilder(
                builder: (context, batas) {
                  final lebar = batas.maxWidth.isFinite ? batas.maxWidth : 420.0;
                  final tinggi =
                      batas.maxHeight.isFinite ? batas.maxHeight : 840.0;
                  final jumlahKolom = (lebar / ukuranTile).ceil() + 1;
                  final jumlahBaris = (tinggi / ukuranTile).ceil() + 1;

                  final tile = SvgPicture.asset(
                    ConfigAplikasi.polaLatarAplikasi,
                    width: ukuranTile,
                    height: ukuranTile,
                    colorFilter: ColorFilter.mode(warnaPola, BlendMode.srcIn),
                  );

                  return ClipRect(
                    child: OverflowBox(
                      alignment: Alignment.topLeft,
                      minWidth: 0,
                      minHeight: 0,
                      maxWidth: double.infinity,
                      maxHeight: double.infinity,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: List.generate(
                          jumlahBaris,
                          (_) => Row(
                            mainAxisSize: MainAxisSize.min,
                            children: List.generate(jumlahKolom, (_) => tile),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
        anak,
      ],
    );
  }
}
