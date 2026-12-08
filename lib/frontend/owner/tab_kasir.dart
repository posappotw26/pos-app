import 'package:flutter/material.dart';

import '../../backend/model/model_brand.dart';
import '../../backend/model/model_transaksi.dart';
import '../../backend/model/profil_owner.dart';
import '../../config/tema_aplikasi.dart';
import '../kasir/tampilan_kasir.dart';
import '../komponen/kartu_kontainer.dart';

/// Tab Mesin Kasir sisi Owner.
/// Jika belum ada Brand & Cabang, tampil Empty State.
/// Jika sudah ada, langsung membuka TampilanKasir siap transaksi tanpa layar blur/PIN.
class TabKasir extends StatelessWidget {
  const TabKasir({
    super.key,
    required this.profil,
    this.brandAktif,
    this.cabangAktif,
    this.shiftAktif,
    this.aktifDiTab = false,
    required this.saatKlikBuatBrand,
    required this.saatToggleShiftOwner,
    required this.saatTransaksiSelesai,
  });

  final ProfilOwner profil;
  final Brand? brandAktif;
  final Cabang? cabangAktif;
  final ShiftKasir? shiftAktif;
  final bool aktifDiTab;
  final VoidCallback saatKlikBuatBrand;
  final VoidCallback saatToggleShiftOwner;
  final VoidCallback saatTransaksiSelesai;

  @override
  Widget build(BuildContext context) {
    if (brandAktif != null && cabangAktif != null) {
      return TampilanKasir(
        brand: brandAktif!,
        cabang: cabangAktif!,
        ownerId: profil.id,
        namaKasir: profil.nama,
        peranKasir: 'owner',
        aktifDiTab: aktifDiTab,
        shiftAktif: shiftAktif,
        tampilkanToggleShiftOwner: true,
        saatToggleShiftOwner: saatToggleShiftOwner,
        saatTransaksiSelesai: saatTransaksiSelesai,
      );
    }

    final temaGelap = Theme.of(context).brightness == Brightness.dark;
    final teksSekunder = temaGelap
        ? TemaAplikasi.teksSekunderGelap
        : TemaAplikasi.teksSekunderTerang;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 28, 16, 110),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: KartuKontainer(
            padding: const EdgeInsets.all(24),
            anak: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: temaGelap
                        ? const Color(0xFF1E3A5F)
                        : TemaAplikasi.biruMuda,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.point_of_sale_rounded,
                    size: 36,
                    color: temaGelap
                        ? const Color(0xFF60A5FA)
                        : TemaAplikasi.biruUtama,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Mesin Kasir Belum Aktif',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Buat Brand dan Cabang terlebih dahulu agar Anda dapat menambahkan produk dan mulai mencatat transaksi kasir.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.45,
                    color: teksSekunder,
                  ),
                ),
                const SizedBox(height: 20),
                ElevatedButton.icon(
                  onPressed: saatKlikBuatBrand,
                  icon: const Icon(Icons.add_business_rounded),
                  label: const Text('Buat Brand & Cabang'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
