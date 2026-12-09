import 'package:flutter/material.dart';

import '../../backend/layanan/layanan_kasir.dart';
import '../../backend/layanan/util_keamanan.dart';
import '../../config/tema_aplikasi.dart';

/// Grafik tren penjualan interaktif (Flat Design 2.0).
/// Ketuk batang grafik untuk melihat detail Omset, Jumlah Transaksi, & Total Item Terjual.
class GrafikPenjualan extends StatefulWidget {
  const GrafikPenjualan({
    super.key,
    required this.titikGrafik,
    this.periode = PeriodeLaporan.hari,
  });

  final List<TitikGrafik> titikGrafik;
  final PeriodeLaporan periode;

  @override
  State<GrafikPenjualan> createState() => _GrafikPenjualanState();
}

class _GrafikPenjualanState extends State<GrafikPenjualan> {
  int? _indeksDipilih;

  @override
  void didUpdateWidget(covariant GrafikPenjualan oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.periode != widget.periode ||
        oldWidget.titikGrafik.length != widget.titikGrafik.length) {
      _indeksDipilih = null;
    }
  }

  String _judulDetail(String label) {
    switch (widget.periode) {
      case PeriodeLaporan.hari:
        final bagian = label.split('-');
        if (bagian.length == 2) {
          return 'Pukul ${bagian[0]}:00 – ${bagian[1]}:00';
        }
        return 'Jam $label';
      case PeriodeLaporan.minggu:
        const petaHari = {
          'Sen': 'Hari Senin',
          'Sel': 'Hari Selasa',
          'Rab': 'Hari Rabu',
          'Kam': 'Hari Kamis',
          'Jum': 'Hari Jumat',
          'Sab': 'Hari Sabtu',
          'Min': 'Hari Minggu',
        };
        return petaHari[label] ?? label;
      case PeriodeLaporan.bulan:
        return 'Minggu ke-${label.replaceFirst("M", "")}';
      case PeriodeLaporan.tahun:
        return 'Bulan $label';
    }
  }

  String get _keteranganSumbu {
    switch (widget.periode) {
      case PeriodeLaporan.hari:
        return 'Rentang waktu (jam): 00-06 = 00:00–06:00, 06-12 = 06:00–12:00, dst.';
      case PeriodeLaporan.minggu:
        return 'Hari dalam minggu terpilih (Senin – Minggu).';
      case PeriodeLaporan.bulan:
        return 'M1–M5 = Minggu ke-1 sampai ke-5 dalam bulan terpilih.';
      case PeriodeLaporan.tahun:
        return 'Bulan Januari – Desember (geser ke samping untuk melihat semua bulan).';
    }
  }

  @override
  Widget build(BuildContext context) {
    final temaGelap = Theme.of(context).brightness == Brightness.dark;
    final warnaBar =
        temaGelap ? const Color(0xFF3B82F6) : TemaAplikasi.biruUtama;
    final warnaBarAktif =
        temaGelap ? const Color(0xFF60A5FA) : TemaAplikasi.biruTua;
    final warnaLatarBar =
        temaGelap ? const Color(0xFF1F1F1F) : const Color(0xFFEFF6FF);
    final teksSekunder = temaGelap
        ? TemaAplikasi.teksSekunderGelap
        : TemaAplikasi.teksSekunderTerang;

    if (widget.titikGrafik.isEmpty) {
      return const SizedBox(
        height: 150,
        child: Center(child: Text('Belum ada data grafik.')),
      );
    }

    final nilaiMaks = widget.titikGrafik.fold<int>(
      0,
      (maks, item) => item.nilai > maks ? item.nilai : maks,
    );

    final titikAktif = (_indeksDipilih != null &&
            _indeksDipilih! >= 0 &&
            _indeksDipilih! < widget.titikGrafik.length)
        ? widget.titikGrafik[_indeksDipilih!]
        : null;

    Widget bangunBatang(int indeks, TitikGrafik titik) {
      final terpilih = _indeksDipilih == indeks;
      final rasio = nilaiMaks > 0 ? (titik.nilai / nilaiMaks) : 0.0;
      final tinggiBar =
          (rasio * 110).clamp(titik.nilai > 0 ? 10.0 : 4.0, 110.0);

      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          setState(() {
            _indeksDipilih = terpilih ? null : indeks;
          });
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3.5),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              SizedBox(
                height: 18,
                child: Center(
                  child: titik.nilai > 0
                      ? FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            _ringkasAngka(titik.nilai),
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight:
                                  terpilih ? FontWeight.w900 : FontWeight.w700,
                              color: terpilih ? warnaBarAktif : warnaBar,
                            ),
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              ),
              const SizedBox(height: 4),
              Container(
                height: 114,
                alignment: Alignment.bottomCenter,
                decoration: BoxDecoration(
                  color: warnaLatarBar,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOut,
                  width: double.infinity,
                  height: tinggiBar,
                  decoration: BoxDecoration(
                    color: terpilih
                        ? warnaBarAktif
                        : (titik.nilai > 0
                            ? warnaBar
                            : warnaBar.withValues(alpha: 0.18)),
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 18,
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      titik.label,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight:
                            terpilih ? FontWeight.w800 : FontWeight.w600,
                        color: terpilih ? warnaBar : teksSekunder,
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

    final grafikRow = widget.titikGrafik.length > 7
        ? SizedBox(
            height: 174,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: List.generate(
                  widget.titikGrafik.length,
                  (i) => SizedBox(
                    width: 44,
                    child: bangunBatang(i, widget.titikGrafik[i]),
                  ),
                ),
              ),
            ),
          )
        : SizedBox(
            height: 174,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: List.generate(
                widget.titikGrafik.length,
                (i) => Expanded(
                  child: bangunBatang(i, widget.titikGrafik[i]),
                ),
              ),
            ),
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (titikAktif != null) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: temaGelap
                  ? const Color(0xFF1E3A5F).withValues(alpha: 0.45)
                  : TemaAplikasi.biruMuda,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _judulDetail(titikAktif.label),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: temaGelap
                              ? const Color(0xFF93C5FD)
                              : TemaAplikasi.biruTua,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${UtilKeamanan.formatRupiah(titikAktif.nilai)}  •  ${titikAktif.jumlahItem} Item Terjual  •  ${titikAktif.jumlahTransaksi} Transaksi',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: () => setState(() => _indeksDipilih = null),
                  icon: const Icon(Icons.close_rounded, size: 18),
                ),
              ],
            ),
          ),
        ],
        grafikRow,
        const SizedBox(height: 10),
        Text(
          '$_keteranganSumbu Ketuk batang grafik untuk melihat detail omset & item terjual.',
          style: TextStyle(
            fontSize: 11.5,
            height: 1.35,
            color: teksSekunder,
          ),
        ),
      ],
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
