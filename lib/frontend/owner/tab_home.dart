import 'package:flutter/material.dart';

import '../../backend/layanan/util_keamanan.dart';
import '../../backend/model/model_brand.dart';
import '../../backend/model/profil_owner.dart';
import '../../config/tema_aplikasi.dart';
import '../komponen/kartu_kontainer.dart';

/// Tab Home sisi Owner (Default Tab).
/// Menampilkan Empty State jika belum ada Brand & Cabang, atau Greeting Card + 7 Menu Utama simetris.
class TabHome extends StatelessWidget {
  const TabHome({
    super.key,
    required this.profil,
    required this.omzetHariIni,
    required this.jumlahPendingSync,
    required this.sedangOnline,
    this.brandAktif,
    this.cabangAktif,
    required this.saatKlikBuatBrand,
    required this.saatBukaBrand,
    required this.saatBukaProduk,
    required this.saatBukaKaryawan,
    required this.saatBukaDiskon,
    required this.saatBukaPembayaran,
    required this.saatBukaStruk,
    required this.saatBukaLaporan,
  });

  final ProfilOwner profil;
  final int omzetHariIni;
  final int jumlahPendingSync;
  final bool sedangOnline;
  final Brand? brandAktif;
  final Cabang? cabangAktif;
  final VoidCallback saatKlikBuatBrand;
  final VoidCallback saatBukaBrand;
  final VoidCallback saatBukaProduk;
  final VoidCallback saatBukaKaryawan;
  final VoidCallback saatBukaDiskon;
  final VoidCallback saatBukaPembayaran;
  final VoidCallback saatBukaStruk;
  final VoidCallback saatBukaLaporan;

  bool get _sudahAdaToko => brandAktif != null && cabangAktif != null;

  @override
  Widget build(BuildContext context) {
    final temaGelap = Theme.of(context).brightness == Brightness.dark;
    final teksSekunder = temaGelap
        ? TemaAplikasi.teksSekunderGelap
        : TemaAplikasi.teksSekunderTerang;
    final lebar = MediaQuery.of(context).size.width;
    final kolomMenu = lebar >= 860 ? 4 : (lebar >= 560 ? 3 : 2);

    final daftarMenu = [
      (
        ikon: Icons.storefront_rounded,
        judul: 'Brand & Cabang',
        subjudul: 'Maks 3 Brand • 5 Cabang',
        aksi: saatBukaBrand,
      ),
      (
        ikon: Icons.inventory_2_outlined,
        judul: 'Kelola Produk',
        subjudul: 'Foto, varian, & tersedia',
        aksi: saatBukaProduk,
      ),
      (
        ikon: Icons.badge_outlined,
        judul: 'Kelola Karyawan',
        subjudul: '3 Aktif • 2 Cuti & PIN',
        aksi: saatBukaKaryawan,
      ),
      (
        ikon: Icons.local_offer_outlined,
        judul: 'Kelola Diskon',
        subjudul: 'Promo persen & nominal',
        aksi: saatBukaDiskon,
      ),
      (
        ikon: Icons.qr_code_2_rounded,
        judul: 'Pembayaran',
        subjudul: 'Tunai & QRIS Statis',
        aksi: saatBukaPembayaran,
      ),
      (
        ikon: Icons.receipt_long_outlined,
        judul: 'Struk & Cetak',
        subjudul: 'Live preview & printer',
        aksi: saatBukaStruk,
      ),
      (
        ikon: Icons.bar_chart_rounded,
        judul: 'Laporan',
        subjudul: 'Grafik, riwayat, & void',
        aksi: saatBukaLaporan,
      ),
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 114),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Greeting Card Simetris
              KartuKontainer(
                warnaLatar: temaGelap
                    ? const Color(0xFF152946)
                    : TemaAplikasi.biruUtama,
                warnaGaris: temaGelap
                    ? const Color(0xFF284B7A)
                    : TemaAplikasi.biruTua,
                padding: const EdgeInsets.all(20),
                anak: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Text(
                            'Halo, ${profil.nama}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        _BadgeStatusKoneksi(
                          online: sedangOnline,
                          pending: jumlahPendingSync,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.13),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Omzet Hari Ini',
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.85),
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  UtilKeamanan.formatRupiah(omzetHariIni),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (_sudahAdaToko) ...[
                            Container(
                              width: 1,
                              height: 34,
                              color: Colors.white.withValues(alpha: 0.25),
                            ),
                            const SizedBox(width: 14),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  'Kode Cabang',
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.85),
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  cabangAktif!.kodeCabang,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 1.5,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 18),

              if (!_sudahAdaToko)
                KartuKontainer(
                  padding: const EdgeInsets.all(22),
                  anak: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: temaGelap
                              ? const Color(0xFF1E3A5F)
                              : TemaAplikasi.biruMuda,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          Icons.storefront_outlined,
                          size: 30,
                          color: temaGelap
                              ? const Color(0xFF60A5FA)
                              : TemaAplikasi.biruUtama,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Mulai Usaha Anda di POS App',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Anda belum memiliki Brand dan Cabang. Buat Brand pertama beserta Cabang 1 terlebih dahulu untuk membuka 7 menu kelola dan Mesin Kasir.',
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.45,
                          color: teksSekunder,
                        ),
                      ),
                      const SizedBox(height: 18),
                      ElevatedButton.icon(
                        onPressed: saatKlikBuatBrand,
                        icon: const Icon(Icons.add_business_rounded),
                        label: const Text('Buat Brand & Cabang'),
                      ),
                    ],
                  ),
                )
              else ...[
                const Text(
                  'Menu Kelola Usaha',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: daftarMenu.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: kolomMenu,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    mainAxisExtent: 126,
                  ),
                  itemBuilder: (_, i) {
                    final m = daftarMenu[i];
                    return _KartuMenu(
                      ikon: m.ikon,
                      judul: m.judul,
                      subjudul: m.subjudul,
                      saatDitekan: m.aksi,
                    );
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _KartuMenu extends StatelessWidget {
  const _KartuMenu({
    required this.ikon,
    required this.judul,
    required this.subjudul,
    required this.saatDitekan,
  });

  final IconData ikon;
  final String judul;
  final String subjudul;
  final VoidCallback saatDitekan;

  @override
  Widget build(BuildContext context) {
    final temaGelap = Theme.of(context).brightness == Brightness.dark;
    return KartuKontainer(
      padding: const EdgeInsets.all(14),
      saatDitekan: saatDitekan,
      anak: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: temaGelap
                      ? const Color(0xFF1E3A5F)
                      : TemaAplikasi.biruMuda,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  ikon,
                  size: 22,
                  color: temaGelap
                      ? const Color(0xFF60A5FA)
                      : TemaAplikasi.biruUtama,
                ),
              ),
              Icon(
                Icons.arrow_forward_ios_rounded,
                size: 13,
                color: temaGelap
                    ? TemaAplikasi.teksSekunderGelap
                    : TemaAplikasi.teksSekunderTerang,
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                judul,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 14.5,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subjudul,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  color: temaGelap
                      ? TemaAplikasi.teksSekunderGelap
                      : TemaAplikasi.teksSekunderTerang,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BadgeStatusKoneksi extends StatelessWidget {
  const _BadgeStatusKoneksi({
    required this.online,
    required this.pending,
  });

  final bool online;
  final int pending;

  @override
  Widget build(BuildContext context) {
    final teks = pending > 0
        ? '$pending Antre'
        : (online ? 'Tersinkron' : 'Offline');
    final warnaTitik = pending > 0
        ? const Color(0xFFFFB74D)
        : (online ? const Color(0xFF69F0AE) : const Color(0xFFCFD8DC));

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: warnaTitik,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            teks,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
