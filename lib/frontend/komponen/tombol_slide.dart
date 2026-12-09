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

  void _lepas() {
    if (_selesai) return;
    setState(() => _sedangGeser = false);
    // Sinkronkan posisi controller ke progres terkini sebelum animasi snap!
    _animasi.value = _progres;
    if (_progres >= 0.70) {
      HapticFeedback.mediumImpact();
      _animasi
          .animateTo(
            1.0,
            curve: Curves.easeOutCubic,
            duration: const Duration(milliseconds: 220),
          )
          .whenComplete(() {
        if (!mounted) return;
        setState(() {
          _progres = 1.0;
          _selesai = true;
        });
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
      // Kurang dari 70%: otomatis kembali mulus ke kiri.
      _animasi.animateTo(
        0.0,
        curve: Curves.easeOutCubic,
        duration: const Duration(milliseconds: 260),
      );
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
          onHorizontalDragEnd: (_) => _lepas(),
          onHorizontalDragCancel: _lepas,
          child: AnimatedScale(
            scale: _sedangGeser ? 1.02 : 1.0,
            duration: const Duration(milliseconds: 150),
            curve: Curves.easeOut,
            child: Container(
              height: widget.tinggi,
              decoration: TemaAplikasi.dekorasiBrutal(
                temaGelap: temaGelap,
                warnaLatar: temaGelap
                    ? const Color(0xFF162236)
                    : TemaAplikasi.biruMuda,
                radius: 14,
                tebalGaris: 2,
                offsetBayangan: 4,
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
                                ? TemaAplikasi.teksUtamaGelap
                                : TemaAplikasi.teksUtamaTerang,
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
                    width:
                        (_progres * (lebarTrack - 6)).clamp(0.0, lebarTrack - 6),
                    child: Container(
                      decoration: BoxDecoration(
                        color: TemaAplikasi.biruUtama,
                        borderRadius: BorderRadius.circular(10),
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
                        color: _progres >= 0.70
                            ? TemaAplikasi.hijauSukses
                            : TemaAplikasi.biruUtama,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        _progres >= 0.70
                            ? Icons.check_rounded
                            : Icons.keyboard_double_arrow_right_rounded,
                        size: (widget.tinggi - 6) * 0.48,
                        color: Colors.white,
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
