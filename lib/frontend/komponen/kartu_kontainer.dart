import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../config/tema_aplikasi.dart';

/// Komponen kartu standar bergaya Flat Design 2.0:
/// permukaan bersih dengan garis tepi sangat halus dan bayangan elevasi lembut.
/// - Kartu berlatar biru otomatis memakai gradasi halus.
/// - Kartu yang bisa diketuk memberi umpan balik: mengecil sedikit saat ditekan,
///   overlay lembut, dan getaran ringan.
class KartuKontainer extends StatefulWidget {
  const KartuKontainer({
    super.key,
    required this.anak,
    this.padding = const EdgeInsets.all(16),
    this.warnaLatar,
    this.radius = 16,
    this.saatDitekan,
  });

  final Widget anak;
  final EdgeInsetsGeometry padding;
  final Color? warnaLatar;
  final double radius;
  final VoidCallback? saatDitekan;

  @override
  State<KartuKontainer> createState() => _KartuKontainerState();
}

class _KartuKontainerState extends State<KartuKontainer> {
  bool _ditekan = false;

  static const Color _biruGelapKartu = Color(0xFF152946);

  bool get _latarBiru =>
      widget.warnaLatar == TemaAplikasi.biruUtama ||
      widget.warnaLatar == _biruGelapKartu;

  void _setDitekan(bool nilai) {
    if (_ditekan == nilai || !mounted) return;
    setState(() => _ditekan = nilai);
  }

  @override
  Widget build(BuildContext context) {
    final temaGelap = Theme.of(context).brightness == Brightness.dark;
    final dekorasi = TemaAplikasi.dekorasiBrutal(
      temaGelap: temaGelap,
      warnaLatar: widget.warnaLatar,
      radius: widget.radius,
      tebalGaris: 1,
      offsetBayangan: 4,
    );

    final gradasi = _latarBiru
        ? (widget.warnaLatar == _biruGelapKartu
            ? const [Color(0xFF1B3763), Color(0xFF0F1E36)]
            : const [Color(0xFF3B82F6), Color(0xFF1D4ED8)])
        : null;

    final isi = Container(
      padding: widget.padding,
      decoration: gradasi == null
          ? dekorasi
          : dekorasi.copyWith(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: gradasi,
              ),
            ),
      child: widget.anak,
    );

    if (widget.saatDitekan == null) return isi;

    return AnimatedScale(
      scale: _ditekan ? 0.975 : 1,
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOut,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _setDitekan(true),
        onTapUp: (_) => _setDitekan(false),
        onTapCancel: () => _setDitekan(false),
        onTap: () {
          HapticFeedback.selectionClick();
          widget.saatDitekan!();
        },
        child: Stack(
          children: [
            isi,
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedOpacity(
                  opacity: _ditekan ? 1 : 0,
                  duration: const Duration(milliseconds: 120),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: (temaGelap ? Colors.white : Colors.black)
                          .withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(widget.radius),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
