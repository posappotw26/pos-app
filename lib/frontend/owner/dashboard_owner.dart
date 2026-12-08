import 'package:flutter/material.dart';

import '../../backend/data/database_lokal.dart';
import '../../backend/layanan/layanan_auth.dart';
import '../../backend/layanan/layanan_kasir.dart';
import '../../backend/layanan/layanan_sync.dart';
import '../../backend/layanan/layanan_toko.dart';
import '../../backend/layanan/util_keamanan.dart';
import '../../backend/model/model_brand.dart';
import '../../backend/model/model_pengaturan.dart';
import '../../backend/model/model_transaksi.dart';
import '../../backend/model/profil_owner.dart';
import '../../config/config_aplikasi.dart';
import '../../config/tema_aplikasi.dart';
import '../auth/halaman_masuk.dart';
import '../komponen/navbar_mengambang.dart';
import '../komponen/tumpukan_tab.dart';
import 'halaman_brand.dart';
import 'halaman_diskon.dart';
import 'halaman_karyawan.dart';
import 'halaman_laporan.dart';
import 'halaman_pembayaran.dart';
import 'halaman_produk.dart';
import 'halaman_struk.dart';
import 'tab_akun.dart';
import 'tab_home.dart';
import 'tab_kasir.dart';

/// Dashboard Owner (Super Admin) lengkap dengan Header 2 Layer, Floating Navbar 3 Tab,
/// pengalih Brand & Cabang, Notifikasi berfilter, Empty State, 7 Menu Utama, & Mesin Kasir.
class DashboardOwner extends StatefulWidget {
  const DashboardOwner({
    super.key,
    required this.profilAwal,
  });

  final ProfilOwner profilAwal;

  @override
  State<DashboardOwner> createState() => _DashboardOwnerState();
}

class _DashboardOwnerState extends State<DashboardOwner> {
  late ProfilOwner _profil;
  int _indeksTab = 1; // 0 = Mesin Kasir, 1 = Home (Default), 2 = Akun
  bool _sedangOnline = true;
  int _jumlahPendingSync = 0;
  String? _terakhirSync;
  int _omzetHariIni = 0;

  List<Brand> _daftarBrand = [];
  List<Cabang> _daftarCabang = [];
  Brand? _brandAktif;
  Cabang? _cabangAktif;
  ShiftKasir? _shiftAktif;
  List<NotifikasiApp> _notifikasi = [];

  @override
  void initState() {
    super.initState();
    _profil = widget.profilAwal;
    LayananToko.instansi.sinyalPerubahan.addListener(_muatSemuaData);
    _muatSemuaData();
    _sinkronAwalLatarBelakang();
  }

  @override
  void dispose() {
    LayananToko.instansi.sinyalPerubahan.removeListener(_muatSemuaData);
    super.dispose();
  }

  Future<void> _sinkronAwalLatarBelakang() async {
    await LayananSync.instansi.sinkronkanSemuaOwner();
    if (mounted) await _muatSemuaData();
  }

  Future<void> _muatSemuaData() async {
    final lokal = DatabaseLokal.instansi;
    final online = await UtilKeamanan.cekKoneksiInternet();
    final pending = await lokal.hitungAntreanBelumTerkirim();
    final terakhir = await lokal.ambilNilaiSesi('terakhir_sync');
    final profilLokal = await lokal.ambilProfilOwner();
    final brands = await lokal.ambilSemuaBrandAktif();
    final cabangs = await lokal.ambilCabangAktif();
    final cabangTersimpanId = await lokal.ambilNilaiSesi('cabang_aktif_id');

    Cabang? cabangDipilih;
    Brand? brandDipilih;

    if (cabangs.isNotEmpty) {
      cabangDipilih = cabangs.firstWhere(
        (c) => c.id == cabangTersimpanId,
        orElse: () => cabangs.first,
      );
      if (brands.isNotEmpty) {
        brandDipilih = brands.firstWhere(
          (b) => b.id == cabangDipilih!.brandId,
          orElse: () => brands.first,
        );
      }
      await lokal.simpanNilaiSesi('cabang_aktif_id', cabangDipilih.id);
    }

    final omzet = cabangDipilih != null
        ? await LayananKasir.instansi.hitungOmzetHariIni(
            cabangId: cabangDipilih.id,
          )
        : 0;

    final shift = cabangDipilih != null
        ? await lokal.ambilShiftAktif(cabangDipilih.id)
        : null;

    final notifs = await lokal.ambilNotifikasi(peran: 'owner');

    if (!mounted) return;
    setState(() {
      _sedangOnline = online;
      _jumlahPendingSync = pending;
      _terakhirSync = terakhir;
      if (profilLokal != null) _profil = profilLokal;
      _daftarBrand = brands;
      _daftarCabang = cabangs;
      _brandAktif = brandDipilih;
      _cabangAktif = cabangDipilih;
      _omzetHariIni = omzet;
      _shiftAktif = shift;
      _notifikasi = notifs;
    });
  }

  Future<void> _sinkronkanData() async {
    final respon = await LayananAuth.instansi.sinkronkanSekarang();
    await _muatSemuaData();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(respon.pesan ?? 'Status sinkronisasi diperbarui.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _toggleShiftOwner() async {
    if (_cabangAktif == null) return;
    if (_shiftAktif != null) {
      await LayananKasir.instansi.akhiriShift(_shiftAktif!);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Shift Owner diakhiri.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else {
      await LayananKasir.instansi.mulaiShift(
        cabangId: _cabangAktif!.id,
        ownerId: _profil.id,
        namaKasir: _profil.nama,
        peran: 'owner',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Shift Owner dimulai.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
    await _muatSemuaData();
  }

  Future<void> _bukaHalaman(Widget halaman) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => halaman),
    );
    await _muatSemuaData();
  }

  void _bukaSheetBrandCabang() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Pilih Brand & Cabang',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              if (_daftarBrand.isEmpty) ...[
                const Text(
                  'Belum ada Brand dan Cabang terdaftar. Buat Brand pertama Anda sekarang.',
                ),
                const SizedBox(height: 14),
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    _bukaHalaman(
                      HalamanBrand(
                        ownerId: _profil.id,
                        langsungBukaFormBaru: true,
                      ),
                    );
                  },
                  icon: const Icon(Icons.add_business_rounded),
                  label: const Text('Buat Brand & Cabang'),
                ),
              ] else ...[
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final brand in _daftarBrand) ...[
                        Padding(
                          padding: const EdgeInsets.only(top: 8, bottom: 4),
                          child: Text(
                            '${brand.nama} (${brand.kategori})',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: TemaAplikasi.biruUtama,
                            ),
                          ),
                        ),
                        for (final c in _daftarCabang
                            .where((x) => x.brandId == brand.id))
                          ListTile(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            selected: _cabangAktif?.id == c.id,
                            selectedTileColor: TemaAplikasi.biruMuda,
                            leading: Icon(
                              _cabangAktif?.id == c.id
                                  ? Icons.check_circle_rounded
                                  : Icons.storefront_outlined,
                              color: TemaAplikasi.biruUtama,
                            ),
                            title: Text(
                              c.nama,
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Text(
                              c.alamat,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            onTap: () async {
                              await DatabaseLokal.instansi.simpanNilaiSesi(
                                'cabang_aktif_id',
                                c.id,
                              );
                              if (ctx.mounted) Navigator.pop(ctx);
                              await _muatSemuaData();
                            },
                          ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    _bukaHalaman(HalamanBrand(ownerId: _profil.id));
                  },
                  icon: const Icon(Icons.settings_outlined, size: 18),
                  label: const Text('Kelola Brand & Cabang'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _bukaNotifikasiOwner() async {
    await DatabaseLokal.instansi.tandaiSemuaNotifikasiDibaca('owner');
    String modeFilter = 'semua'; // 'semua' | 'brand' | 'cabang'

    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) {
          final daftarTampil = _notifikasi.where((n) {
            if (modeFilter == 'brand' && _brandAktif != null) {
              return n.brandId == _brandAktif!.id;
            }
            if (modeFilter == 'cabang' && _cabangAktif != null) {
              return n.cabangId == _cabangAktif!.id;
            }
            return true;
          }).toList();

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Notifikasi Owner',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('Semua'),
                        selected: modeFilter == 'semua',
                        onSelected: (_) =>
                            setModal(() => modeFilter = 'semua'),
                      ),
                      ChoiceChip(
                        label: Text(
                          _brandAktif != null
                              ? 'Brand: ${_brandAktif!.nama}'
                              : 'Pilih Brand',
                        ),
                        selected: modeFilter == 'brand',
                        onSelected: (_) =>
                            setModal(() => modeFilter = 'brand'),
                      ),
                      ChoiceChip(
                        label: Text(
                          _cabangAktif != null
                              ? 'Cabang: ${_cabangAktif!.nama}'
                              : 'Pilih Cabang',
                        ),
                        selected: modeFilter == 'cabang',
                        onSelected: (_) =>
                            setModal(() => modeFilter = 'cabang'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (daftarTampil.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Center(child: Text('Belum ada notifikasi.')),
                    )
                  else
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 360),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: daftarTampil.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (_, i) {
                          final n = daftarTampil[i];
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                              n.tipe == 'minta_kode'
                                  ? Icons.vpn_key_outlined
                                  : (n.tipe == 'transaksi'
                                      ? Icons.receipt_outlined
                                      : Icons.notifications_none_rounded),
                              color: TemaAplikasi.biruUtama,
                            ),
                            title: Text(
                              n.judul,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                            subtitle: Text(
                              '${n.pesan}\n${UtilKeamanan.formatWaktu(n.dibuatPada)}',
                              style: const TextStyle(fontSize: 12),
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
    await _muatSemuaData();
  }

  void _kembaliKeHalamanMasuk() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const HalamanMasuk()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final temaGelap = Theme.of(context).brightness == Brightness.dark;
    final warnaHeader = temaGelap
        ? TemaAplikasi.permukaanGelap
        : TemaAplikasi.permukaanTerang;
    final warnaGaris =
        temaGelap ? TemaAplikasi.garisGelap : TemaAplikasi.garisTerang;

    final teksChipAktif = (_brandAktif != null && _cabangAktif != null)
        ? '${_brandAktif!.nama} • ${_cabangAktif!.nama}'
        : 'Belum ada Brand & Cabang';

    final jumlahBelumDibaca =
        _notifikasi.where((n) => !n.sudahDibaca).length;

    return Scaffold(
      extendBody: true,
      body: Column(
        children: [
          // Header 2 Layer
          Container(
            decoration: BoxDecoration(
              color: warnaHeader,
              border: Border(
                bottom: BorderSide(color: warnaGaris, width: 1.1),
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Layer 1 (Tetap): Nama Aplikasi
                    const Text(
                      ConfigAplikasi.namaAplikasi,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.2,
                      ),
                    ),
                    const SizedBox(height: 8),
                // Layer 2: Kiri Dropdown Brand & Cabang, Kanan Notifikasi (Simetris 44px)
                    Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: _bukaSheetBrandCabang,
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              height: 44,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              decoration: BoxDecoration(
                                color: temaGelap
                                    ? const Color(0xFF1E3A5F)
                                    : TemaAplikasi.biruMuda,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: warnaGaris,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.store_mall_directory_outlined,
                                    size: 19,
                                    color: temaGelap
                                        ? const Color(0xFF60A5FA)
                                        : TemaAplikasi.biruUtama,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      teksChipAktif,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: temaGelap
                                            ? const Color(0xFF93C5FD)
                                            : TemaAplikasi.biruTua,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Icon(
                                    Icons.keyboard_arrow_down_rounded,
                                    size: 20,
                                    color: temaGelap
                                        ? const Color(0xFF60A5FA)
                                        : TemaAplikasi.biruUtama,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                          width: 44,
                          height: 44,
                          child: OutlinedButton(
                            onPressed: _bukaNotifikasiOwner,
                            style: OutlinedButton.styleFrom(
                              minimumSize: Size.zero,
                              padding: EdgeInsets.zero,
                              side: BorderSide(color: warnaGaris),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: Badge(
                              isLabelVisible: jumlahBelumDibaca > 0,
                              label: Text('$jumlahBelumDibaca'),
                              child: const Icon(
                                Icons.notifications_outlined,
                                size: 21,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Konten Tab Aktif (dengan animasi pergantian yang mulus)
          Expanded(
            child: TumpukanTab(
              indeks: _indeksTab,
              anak: [
                TabKasir(
                  profil: _profil,
                  brandAktif: _brandAktif,
                  cabangAktif: _cabangAktif,
                  shiftAktif: _shiftAktif,
                  aktifDiTab: _indeksTab == 0,
                  saatKlikBuatBrand: () => _bukaHalaman(
                    HalamanBrand(
                      ownerId: _profil.id,
                      langsungBukaFormBaru: true,
                    ),
                  ),
                  saatToggleShiftOwner: _toggleShiftOwner,
                  saatTransaksiSelesai: _muatSemuaData,
                ),
                TabHome(
                  profil: _profil,
                  omzetHariIni: _omzetHariIni,
                  jumlahPendingSync: _jumlahPendingSync,
                  sedangOnline: _sedangOnline,
                  brandAktif: _brandAktif,
                  cabangAktif: _cabangAktif,
                  saatKlikBuatBrand: () => _bukaHalaman(
                    HalamanBrand(
                      ownerId: _profil.id,
                      langsungBukaFormBaru: true,
                    ),
                  ),
                  saatBukaBrand: () =>
                      _bukaHalaman(HalamanBrand(ownerId: _profil.id)),
                  saatBukaProduk: () {
                    if (_brandAktif == null || _cabangAktif == null) return;
                    _bukaHalaman(
                      HalamanProduk(
                        ownerId: _profil.id,
                        brand: _brandAktif!,
                        cabangAktif: _cabangAktif!,
                      ),
                    );
                  },
                  saatBukaKaryawan: () {
                    if (_brandAktif == null || _cabangAktif == null) return;
                    _bukaHalaman(
                      HalamanKaryawan(
                        ownerId: _profil.id,
                        brand: _brandAktif!,
                        cabang: _cabangAktif!,
                      ),
                    );
                  },
                  saatBukaDiskon: () {
                    if (_brandAktif == null || _cabangAktif == null) return;
                    _bukaHalaman(
                      HalamanDiskon(
                        ownerId: _profil.id,
                        brand: _brandAktif!,
                        cabangAktif: _cabangAktif!,
                      ),
                    );
                  },
                  saatBukaPembayaran: () {
                    if (_brandAktif == null || _cabangAktif == null) return;
                    _bukaHalaman(
                      HalamanPembayaran(
                        ownerId: _profil.id,
                        brand: _brandAktif!,
                        cabang: _cabangAktif!,
                      ),
                    );
                  },
                  saatBukaStruk: () {
                    if (_brandAktif == null || _cabangAktif == null) return;
                    _bukaHalaman(
                      HalamanStruk(
                        ownerId: _profil.id,
                        brand: _brandAktif!,
                        cabang: _cabangAktif!,
                      ),
                    );
                  },
                  saatBukaLaporan: () {
                    if (_brandAktif == null || _cabangAktif == null) return;
                    _bukaHalaman(
                      HalamanLaporan(
                        ownerId: _profil.id,
                        brand: _brandAktif!,
                        cabangAktif: _cabangAktif!,
                      ),
                    );
                  },
                ),
                TabAkun(
                  profil: _profil,
                  sedangOnline: _sedangOnline,
                  jumlahPendingSync: _jumlahPendingSync,
                  terakhirSync: _terakhirSync,
                  saatProfilBerubah: (baru) {
                    setState(() => _profil = baru);
                    _muatSemuaData();
                  },
                  saatSinkronisasi: _sinkronkanData,
                  saatLogoutBerhasil: _kembaliKeHalamanMasuk,
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavbarMengambang(
        indeksAktif: _indeksTab,
        saatDipilih: (indeks) {
          setState(() => _indeksTab = indeks);
          _muatSemuaData();
        },
      ),
    );
  }
}
