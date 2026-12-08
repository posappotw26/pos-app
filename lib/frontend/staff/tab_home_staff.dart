import 'package:flutter/material.dart';

import '../../backend/layanan/util_keamanan.dart';
import '../../backend/model/model_brand.dart';
import '../../backend/model/model_transaksi.dart';
import '../../config/tema_aplikasi.dart';
import '../komponen/kartu_kontainer.dart';

/// Tab Home sisi Staff: Greeting Card + info shift berjalan & 3 menu terbatas.
class TabHomeStaff extends StatelessWidget {
  const TabHomeStaff({
    super.key,
    required this.namaKasir,
    required this.brand,
    required this.cabang,
    this.shiftAktif,
    required this.saatBukaRiwayat,
    required this.saatBukaStatusProduk,
    required this.saatBukaPrinter,
  });

  final String namaKasir;
  final Brand brand;
  final Cabang cabang;
  final ShiftKasir? shiftAktif;
  final VoidCallback saatBukaRiwayat;
  final VoidCallback saatBukaStatusProduk;
  final VoidCallback saatBukaPrinter;

  @override
  Widget build(BuildContext context) {
    final waktuMulai = shiftAktif != null
        ? UtilKeamanan.formatWaktu(shiftAktif!.waktuMulai)
        : '-';

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Greeting Card Staff
              KartuKontainer(
                warnaLatar: TemaAplikasi.biruUtama,
                warnaGaris: TemaAplikasi.biruTua,
                padding: const EdgeInsets.all(20),
                anak: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Halo, $namaKasir',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Shift aktif sejak $waktuMulai',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.92),
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${brand.nama} • ${cabang.nama}',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.82),
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Menu Operasional Kasir',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              _itemMenuStaff(
                ikon: Icons.receipt_long_outlined,
                judul: 'Riwayat Transaksi',
                subjudul: 'Cetak ulang struk (maks 7 hari) & kirim struk',
                aksi: saatBukaRiwayat,
              ),
              const SizedBox(height: 10),
              _itemMenuStaff(
                ikon: Icons.toggle_on_outlined,
                judul: 'Status Produk (Tersedia / Habis)',
                subjudul: 'Sembunyikan sementara barang yang mendadak kosong',
                aksi: saatBukaStatusProduk,
              ),
              const SizedBox(height: 10),
              _itemMenuStaff(
                ikon: Icons.print_outlined,
                judul: 'Pengaturan Printer Bluetooth',
                subjudul: 'Scan, sambungkan ulang, & Test Print printer thermal',
                aksi: saatBukaPrinter,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _itemMenuStaff({
    required IconData ikon,
    required String judul,
    required String subjudul,
    required VoidCallback aksi,
  }) {
    return KartuKontainer(
      padding: const EdgeInsets.all(16),
      saatDitekan: aksi,
      anak: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: TemaAplikasi.biruMuda,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(ikon, color: TemaAplikasi.biruUtama, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  judul,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 2),
                Text(subjudul, style: const TextStyle(fontSize: 12.5)),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded),
        ],
      ),
    );
  }
}
