import 'package:flutter/material.dart';

import '../../config/tema_aplikasi.dart';

/// Komponen kartu standar dengan border dan elevasi tegas agar terpisah jelas dari latar.
class KartuKontainer extends StatelessWidget {
  const KartuKontainer({
    super.key,
    required this.anak,
    this.padding = const EdgeInsets.all(16),
    this.warnaLatar,
    this.warnaGaris,
    this.radius = 16,
    this.saatDitekan,
  });

  final Widget anak;
  final EdgeInsetsGeometry padding;
  final Color? warnaLatar;
  final Color? warnaGaris;
  final double radius;
  final VoidCallback? saatDitekan;

  @override
  Widget build(BuildContext context) {
    final temaGelap = Theme.of(context).brightness == Brightness.dark;
    final latar = warnaLatar ??
        (temaGelap
            ? TemaAplikasi.permukaanGelap
            : TemaAplikasi.permukaanTerang);
    final garis = warnaGaris ??
        (temaGelap ? TemaAplikasi.garisGelap : TemaAplikasi.garisTerang);

    final isi = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: latar,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: garis, width: 1.4),
        boxShadow: [
          BoxShadow(
            color: temaGelap
                ? Colors.black.withValues(alpha: 0.28)
                : TemaAplikasi.biruUtama.withValues(alpha: 0.1),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: anak,
    );

    if (saatDitekan == null) return isi;

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(radius),
      child: InkWell(
        onTap: saatDitekan,
        borderRadius: BorderRadius.circular(radius),
        child: isi,
      ),
    );
  }
}
