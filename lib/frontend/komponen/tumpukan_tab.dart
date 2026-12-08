import 'package:flutter/material.dart';

/// Pengganti IndexedStack dengan animasi pergantian tab yang mulus
/// (fade + slide halus), namun state setiap tab tetap dipertahankan.
class TumpukanTab extends StatelessWidget {
  const TumpukanTab({
    super.key,
    required this.indeks,
    required this.anak,
    this.durasi = const Duration(milliseconds: 260),
  });

  final int indeks;
  final List<Widget> anak;
  final Duration durasi;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        for (int i = 0; i < anak.length; i++)
          _LapisTab(
            tampil: i == indeks,
            durasi: durasi,
            arahMasuk: i >= indeks ? 1.0 : -1.0,
            child: anak[i],
          ),
      ],
    );
  }
}

class _LapisTab extends StatelessWidget {
  const _LapisTab({
    required this.tampil,
    required this.durasi,
    required this.arahMasuk,
    required this.child,
  });

  final bool tampil;
  final Duration durasi;
  final double arahMasuk;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: !tampil,
      child: AnimatedOpacity(
        duration: durasi,
        curve: Curves.easeOut,
        opacity: tampil ? 1 : 0,
        child: AnimatedSlide(
          duration: durasi,
          curve: Curves.easeOutCubic,
          offset: tampil ? Offset.zero : Offset(0.03 * arahMasuk, 0),
          child: ExcludeSemantics(
            excluding: !tampil,
            child: child,
          ),
        ),
      ),
    );
  }
}
