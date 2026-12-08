import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../config/tema_aplikasi.dart';

/// Tombol geser (slide-to-unlock) kustom dengan thumb yang mengikuti jari,
/// isian progres, haptic feedback, dan animasi snap-back yang mulus.
class TombolSlide extends StatefulWidget {
  const TombolSlide({
    super.key,
    required this.label,
    required this.saatSelesai,
    this.tinggi = 58,
    this.ikon = Icons.lock_open_rounded,
  });

  final String label;
  final VoidCallback saatSelesai;
  final double tinggi;
  final IconData ikon;

  @override
  State<TombolSlide> createState() => _TombolSlideState();
}

class _TombolSlideState extends State<TombolSlide>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animasi;
  double _progres = 0;
  bool _sedangGeser = false;
  bool _selesai = false;

  @override
  void initState() {
    super.initState();
    _animasi = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
      value: 0,
    )..addListener(() {
        if (!_sedangGeser) {
          setState(() => _progres = _animasi.value);
        }
      });
  }

  @override
  void dispose() {
    _animasi.dispose();
    super.dispose();
  }

  void _mulaiGeser(DragStartDetails _) {
    if (_selesai) return;
    setState(() => _sedangGeser = true);
    _animasi.stop();
  }

  void _sedangMenggeser(DragUpdateDetails detail, double lebarTrack) {
    if (_selesai) return;
    setState(() {
      _progres = (_progres + detail.primaryDelta! / lebarTrack).clamp(0.0, 1.0);
    });
    if (_progres >= 1.0) HapticFeedback.lightImpact();
  }

  void _lepas(DragEndDetails _) {
    if (_selesai) return;
    setState(() => _sedangGeser = false);
    if (_progres >= 0.88) {
      HapticFeedback.mediumImpact();
      _animasi.animateTo(
        1.0,
        curve: Curves.easeOutCubic,
        duration: const Duration(milliseconds: 160),
      ).whenComplete(() {
        setState(() => _selesai = true);
        widget.saatSelesai();
        // Kembali ke posisi awal untuk pemakaian berikutnya (setelah sheet tertutup).
        Future.delayed(const Duration(milliseconds: 600), () {
          if (mounted) {
            _animasi.value = 0;
            setState(() {
              _progres = 0;
              _selesai = false;
            });
          }
        });
      });
    } else {
      // Snap-back mulus dengan sedikit overshoot.
      _animasi.animateBack(0, curve: Curves.elasticOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    final temaGelap = Theme.of(context).brightness == Brightness.dark;

    return LayoutBuilder(
      builder: (context, batas) {
        final lebarTrack = batas.maxWidth;
        final jarakThumb = (_progres * (lebarTrack - widget.tinggi + 6))
            .clamp(0.0, lebarTrack - widget.tinggi + 6);
        final isiTerlihat = (_progres - 0.35).clamp(0.0, 1.0) / 0.65;

        return GestureDetector(
          onHorizontalDragStart: _mulaiGeser,
          onHorizontalDragUpdate: (d) => _sedangMenggeser(d, lebarTrack),
          onHorizontalDragEnd: _lepas,
          child: AnimatedScale(
            scale: _sedangGeser ? 1.02 : 1.0,
            duration: const Duration(milliseconds: 150),
            curve: Curves.easeOut,
            child: Container(
              height: widget.tinggi,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [
                    TemaAplikasi.biruUtama.withValues(
                      alpha: 0.10 + 0.20 * _progres,
                    ),
                    TemaAplikasi.biruAksen.withValues(
                      alpha: 0.06 + 0.16 * _progres,
                    ),
                  ],
                ),
                borderRadius: BorderRadius.circular(widget.tinggi / 2),
                border: Border.all(
                  color: temaGelap
                      ? TemaAplikasi.garisGelap
                      : TemaAplikasi.garisTerang,
                  width: 1.3,
                ),
              ),
              child: Stack(
                children: [
                  // Teks label, memudar saat thumb mendekat.
                  Positioned.fill(
                    child: Center(
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 120),
                        opacity: 1.0 - isiTerlihat,
                        child: Text(
                          widget.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5,
                            color: temaGelap
                                ? TemaAplikasi.teksSekunderGelap
                                : TemaAplikasi.teksSekunderTerang,
                          ),
                        ),
                      ),
                    ),
                  ),
                  // Isian progres di belakang thumb.
                  Positioned(
                    left: 3,
                    top: 3,
                    bottom: 3,
                    width: (_progres * (lebarTrack - 6)).clamp(0.0, lebarTrack - 6),
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [
                            TemaAplikasi.biruUtama,
                            TemaAplikasi.biruAksen,
                          ],
                        ),
                        borderRadius: BorderRadius.circular(widget.tinggi / 2),
                      ),
                    ),
                  ),
                  // Thumb yang digeser.
                  Positioned(
                    left: 3 + jarakThumb,
                    top: 3,
                    child: Container(
                      width: widget.tinggi - 6,
                      height: widget.tinggi - 6,
                      decoration: BoxDecoration(
                        color: temaGelap
                            ? TemaAplikasi.permukaanGelap
                            : Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _progres > 0.88
                              ? TemaAplikasi.hijauSukses
                              : TemaAplikasi.biruUtama,
                          width: 1.6,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: TemaAplikasi.biruUtama
                                .withValues(alpha: 0.30),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Icon(
                        _progres > 0.88
                            ? Icons.check_rounded
                            : Icons.keyboard_double_arrow_right_rounded,
                        size: (widget.tinggi - 6) * 0.45,
                        color: _progres > 0.88
                            ? TemaAplikasi.hijauSukses
                            : TemaAplikasi.biruUtama,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
