import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../backend/layanan/layanan_mirror.dart';
import '../../backend/layanan/util_keamanan.dart';
import '../../backend/model/model_brand.dart';
import '../../backend/model/model_pengaturan.dart';
import '../../backend/model/model_transaksi.dart';
import '../../config/tema_aplikasi.dart';
import '../komponen/kartu_kontainer.dart';
import '../komponen/pratinjau_struk.dart';

/// Layar Pembayaran Berhasil: status lunas, total & kembalian, Cetak Struk, Kirim Struk, Transaksi Baru.
class HalamanBayarSukses extends StatefulWidget {
  const HalamanBayarSukses({
    super.key,
    required this.transaksi,
    required this.brand,
    required this.cabang,
    required this.pengaturanStruk,
  });

  final Transaksi transaksi;
  final Brand brand;
  final Cabang cabang;
  final PengaturanStruk pengaturanStruk;

  @override
  State<HalamanBayarSukses> createState() => _HalamanBayarSuksesState();
}

class _HalamanBayarSuksesState extends State<HalamanBayarSukses> {
  final GlobalKey _kunciStruk = GlobalKey();
  bool _sedangProses = false;

  @override
  void initState() {
    super.initState();
    // Siarkan layar "Pembayaran Berhasil" ke Layar Pelanggan, lalu kembali standby setelah 5 detik.
    LayananMirror.instansi.kirimStatus(
      cabangId: widget.cabang.id,
      data: DataMirrorPelanggan(
        tahap: 'sukses',
        namaBrand: widget.brand.nama,
        namaCabang: widget.cabang.nama,
        totalBayar: widget.transaksi.totalBayar,
        kembalian: widget.transaksi.kembalian,
      ),
    );
    Future.delayed(const Duration(seconds: 5), () {
      LayananMirror.instansi.kirimStatus(
        cabangId: widget.cabang.id,
        data: DataMirrorPelanggan(
          tahap: 'standby',
          namaBrand: widget.brand.nama,
          namaCabang: widget.cabang.nama,
        ),
      );
    });
  }

  Future<void> _cetakStruk() async {
    final namaPrinter = widget.pengaturanStruk.namaPrinterTerakhir;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          namaPrinter.isNotEmpty
              ? 'Mengirim struk ${widget.transaksi.nomorStruk} (${widget.pengaturanStruk.ukuranKertas}) ke printer "$namaPrinter"...'
              : 'Struk ${widget.transaksi.nomorStruk} siap dicetak (${widget.pengaturanStruk.ukuranKertas}). Hubungkan printer Bluetooth di Pengaturan Struk.',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _kirimStrukDigital() async {
    if (_sedangProses) return;
    setState(() => _sedangProses = true);
    try {
      final boundary = _kunciStruk.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary != null) {
        final image = await boundary.toImage(pixelRatio: 2.5);
        final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
        final ukuranKb = ((byteData?.lengthInBytes ?? 0) / 1024).toStringAsFixed(1);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Gambar struk digital ($ukuranKb KB) berhasil dibuat dan siap dibagikan ke WhatsApp.',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal mengekspor gambar struk: $e'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _sedangProses = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final trx = widget.transaksi;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(true);
      },
      child: Scaffold(
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 8),
                    KartuKontainer(
                      padding: const EdgeInsets.all(22),
                      anak: Column(
                        children: [
                          Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              color: TemaAplikasi.hijauSukses
                                  .withValues(alpha: 0.12),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.check_circle_rounded,
                              size: 40,
                              color: TemaAplikasi.hijauSukses,
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Pembayaran Berhasil!',
                            style: TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${trx.nomorStruk} • ${trx.metodeBayar.toUpperCase()}',
                            style: const TextStyle(
                              fontSize: 13.5,
                              color: TemaAplikasi.teksSekunderTerang,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            UtilKeamanan.formatRupiah(trx.totalBayar),
                            style: const TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w900,
                              color: TemaAplikasi.biruUtama,
                            ),
                          ),
                          if (trx.metodeBayar == 'tunai') ...[
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: TemaAplikasi.biruMuda,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                'Tunai: ${UtilKeamanan.formatRupiah(trx.uangDiterima)}  •  Kembalian: ${UtilKeamanan.formatRupiah(trx.kembalian)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: TemaAplikasi.biruTua,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // 3 Tombol Aksi Utama
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _cetakStruk,
                            icon: const Icon(Icons.print_outlined, size: 20),
                            label: const Text('Cetak Struk'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed:
                                _sedangProses ? null : _kirimStrukDigital,
                            icon: const Icon(Icons.share_outlined, size: 20),
                            label: const Text('Kirim Struk'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ElevatedButton.icon(
                      onPressed: () => Navigator.of(context).pop(true),
                      icon: const Icon(Icons.add_shopping_cart_rounded),
                      label: const Text('Transaksi Baru'),
                    ),

                    const SizedBox(height: 20),

                    // Pratinjau Struk Digital
                    PratinjauStruk(
                      pengaturan: widget.pengaturanStruk,
                      namaBrand: widget.brand.nama,
                      cabang: widget.cabang,
                      transaksi: trx,
                      kunciEkspor: _kunciStruk,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
