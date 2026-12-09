import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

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
import '../komponen/dialog_ringkasan_shift.dart';
import '../komponen/kartu_notifikasi.dart';
import '../komponen/latar_pola_aplikasi.dart';
import '../komponen/navbar_mengambang.dart';
import '../komponen/notifikasi_popup.dart';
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

class _DashboardOwnerState extends State<DashboardOwner>
    with WidgetsBindingObserver {
  late ProfilOwner _profil;
  int _indeksTab = 1; // 0 = Mesin Kasir, 1 = Home (Default), 2 = Akun
  bool _sedangOnline = true;
  bool _sedangAutoSync = false;
  Timer? _timerPantauKoneksi;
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
    WidgetsBinding.instance.addObserver(this);
    _profil = widget.profilAwal;
    LayananToko.instansi.sinyalPerubahan.addListener(_muatSemuaData);
    _muatSemuaData();
    _sinkronAwalLatarBelakang();
    _mulaiPantauKoneksiOtomatis();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timerPantauKoneksi?.cancel();
    LayananToko.instansi.sinyalPerubahan.removeListener(_muatSemuaData);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _cekKoneksiDanAutoSync();
    }
  }

  void _mulaiPantauKoneksiOtomatis() {
    _timerPantauKoneksi?.cancel();
    _timerPantauKoneksi = Timer.periodic(
      const Duration(seconds: 12),
      (_) => _cekKoneksiDanAutoSync(),
    );
  }

  /// Deteksi otomatis transisi offline -> online atau saat ada antrean pending:
  /// langsung sinkronisasi di latar belakang tanpa perlu menekan tombol Sinkronkan.
  Future<void> _cekKoneksiDanAutoSync() async {
    if (_sedangAutoSync || !mounted) return;
    final onlineSekarang = await UtilKeamanan.cekKoneksiInternet();
    if (!mounted) return;

    final baruKembaliOnline = !_sedangOnline && onlineSekarang;
    final perluSyncAntrean = onlineSekarang && _jumlahPendingSync > 0;

    if (onlineSekarang != _sedangOnline) {
      setState(() => _sedangOnline = onlineSekarang);
    }

    if (baruKembaliOnline || perluSyncAntrean) {
      _sedangAutoSync = true;
      try {
        await LayananSync.instansi.sinkronkanSemuaOwner();
        if (mounted) await _muatSemuaData();
      } finally {
        _sedangAutoSync = false;
      }
    }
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
    NotifikasiPopup.tampilkan(
      context,
      respon.pesan ?? 'Status sinkronisasi diperbarui.',
    );
  }

  Future<void> _toggleShiftOwner() async {
    if (_cabangAktif == null) return;
    if (_shiftAktif != null) {
      final ringkasan = await LayananKasir.instansi.hitungRingkasanShift(
        _shiftAktif!,
      );
      if (!mounted) return;
      final konfirmasi = await tampilkanDialogRingkasanShift(
        context: context,
        shift: _shiftAktif!,
        ringkasan: ringkasan,
      );
      if (!konfirmasi || !mounted) return;

      await LayananKasir.instansi.akhiriShift(_shiftAktif!);
      if (!mounted) return;
      NotifikasiPopup.tampilkan(
        context,
        'Shift Owner diakhiri.',
        tipe: TipePopup.info,
      );
    } else {
      await LayananKasir.instansi.mulaiShift(
        cabangId: _cabangAktif!.id,
        ownerId: _profil.id,
        namaKasir: _profil.nama,
        peran: 'owner',
      );
      if (!mounted) return;
      NotifikasiPopup.tampilkan(
        context,
        'Shift Owner dimulai.',
        tipe: TipePopup.sukses,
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
    // Salin kondisi "belum dibaca" agar penanda tetap tampil selama sheet terbuka.
    final daftarTampilAwal = List<NotifikasiApp>.from(_notifikasi);
    String modeFilter = 'semua'; // 'semua' | 'brand' | 'cabang'
    final idTerpilih = <String>{};

    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      isDismissible: true,
      enableDrag: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.25),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) {
          final daftarTampil = daftarTampilAwal.where((n) {
            if (modeFilter == 'brand' && _brandAktif != null) {
              return n.brandId == _brandAktif!.id;
            }
            if (modeFilter == 'cabang' && _cabangAktif != null) {
              return n.cabangId == _cabangAktif!.id;
            }
            return true;
          }).toList();

          final modePilih = idTerpilih.isNotEmpty;
          final jumlahBelumDibaca =
              daftarTampil.where((n) => !n.sudahDibaca).length;
          final temaGelap = Theme.of(ctx).brightness == Brightness.dark;
          final warnaLatarSheet = temaGelap
              ? TemaAplikasi.permukaanGelap
              : TemaAplikasi.permukaanTerang;
          final warnaGarisSheet =
              temaGelap ? TemaAplikasi.garisGelap : TemaAplikasi.garisTerang;

          Future<void> bukaFilterNotif() async {
            final dipilih = await showModalBottomSheet<String>(
              context: ctx,
              showDragHandle: true,
              builder: (fCtx) => SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Filter Notifikasi',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 10),
                      for (final opsi in [
                        (kode: 'semua', label: 'Semua Notifikasi'),
                        (
                          kode: 'brand',
                          label: _brandAktif != null
                              ? 'Brand: ${_brandAktif!.nama}'
                              : 'Brand Aktif',
                        ),
                        (
                          kode: 'cabang',
                          label: _cabangAktif != null
                              ? 'Cabang: ${_cabangAktif!.nama}'
                              : 'Cabang Aktif',
                        ),
                      ])
                        ListTile(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          leading: Icon(
                            modeFilter == opsi.kode
                                ? Icons.radio_button_checked
                                : Icons.radio_button_off,
                            color: modeFilter == opsi.kode
                                ? TemaAplikasi.biruUtama
                                : null,
                          ),
                          title: Text(opsi.label),
                          onTap: () => Navigator.pop(fCtx, opsi.kode),
                        ),
                    ],
                  ),
                ),
              ),
            );
            if (dipilih != null) {
              setModal(() {
                modeFilter = dipilih;
                idTerpilih.clear();
              });
            }
          }

          return BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
            child: Column(
              children: [
                // 30% ruang kosong blur di atas — ketuk untuk menutup
                Expanded(
                  flex: 3,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => Navigator.pop(ctx),
                    child: const SizedBox.expand(),
                  ),
                ),
                // 70% area konten notifikasi
                Expanded(
                  flex: 7,
                  child: Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: warnaLatarSheet,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(22),
                      ),
                      border: Border(
                        top: BorderSide(color: warnaGarisSheet, width: 1),
                      ),
                    ),
                    child: SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Center(
                              child: Container(
                                width: 42,
                                height: 5,
                                margin: const EdgeInsets.only(bottom: 14),
                                decoration: BoxDecoration(
                                  color: warnaGarisSheet,
                                  borderRadius: BorderRadius.circular(99),
                                ),
                              ),
                            ),
                            if (modePilih)
                              Row(
                                children: [
                                  IconButton(
                                    onPressed: () =>
                                        setModal(() => idTerpilih.clear()),
                                    icon: const Icon(Icons.close_rounded),
                                    tooltip: 'Batal Pilih',
                                  ),
                                  Expanded(
                                    child: Text(
                                      '${idTerpilih.length} dipilih',
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: () => setModal(() {
                                      if (idTerpilih.length ==
                                          daftarTampil.length) {
                                        idTerpilih.clear();
                                      } else {
                                        idTerpilih.addAll(
                                          daftarTampil.map((n) => n.id),
                                        );
                                      }
                                    }),
                                    child: Text(
                                      idTerpilih.length == daftarTampil.length
                                          ? 'Batal Semua'
                                          : 'Pilih Semua',
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  FilledButton.icon(
                                    onPressed: () async {
                                      final hapusIds = idTerpilih.toList();
                                      final konfirmasi = await showDialog<bool>(
                                        context: ctx,
                                        builder: (dCtx) => AlertDialog(
                                          title: const Text('Hapus Notifikasi?'),
                                          content: Text(
                                            'Apakah Anda yakin ingin menghapus ${hapusIds.length} notifikasi terpilih?',
                                          ),
                                          actions: [
                                            TextButton(
                                              onPressed: () =>
                                                  Navigator.pop(dCtx, false),
                                              child: const Text('Batal'),
                                            ),
                                            FilledButton(
                                              onPressed: () =>
                                                  Navigator.pop(dCtx, true),
                                              style: FilledButton.styleFrom(
                                                backgroundColor:
                                                    TemaAplikasi.merahBahaya,
                                              ),
                                              child: const Text('Hapus'),
                                            ),
                                          ],
                                        ),
                                      );
                                      if (konfirmasi != true) return;
                                      await LayananToko.instansi
                                          .hapusNotifikasi(hapusIds);
                                      if (!ctx.mounted) return;
                                      setModal(() {
                                        daftarTampilAwal.removeWhere(
                                          (n) => hapusIds.contains(n.id),
                                        );
                                        idTerpilih.clear();
                                      });
                                    },
                                    style: FilledButton.styleFrom(
                                      backgroundColor: TemaAplikasi.merahBahaya,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                      ),
                                    ),
                                    icon: const Icon(
                                      Icons.delete_outline_rounded,
                                      size: 18,
                                    ),
                                    label: const Text('Hapus'),
                                  ),
                                ],
                              )
                            else
                              Row(
                                children: [
                                  Container(
                                    width: 38,
                                    height: 38,
                                    decoration: const BoxDecoration(
                                      color: TemaAplikasi.biruMuda,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.all(8),
                                      child: Image.asset(
                                        'assets/logo/notification.png',
                                        fit: BoxFit.contain,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'Notifikasi Owner',
                                          style: TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        if (modeFilter != 'semua')
                                          Text(
                                            modeFilter == 'brand'
                                                ? 'Filter: Brand ${_brandAktif?.nama ?? ""}'
                                                : 'Filter: Cabang ${_cabangAktif?.nama ?? ""}',
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w600,
                                              color: TemaAplikasi.biruUtama,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  SizedBox(
                                    width: 40,
                                    height: 40,
                                    child: OutlinedButton(
                                      onPressed: bukaFilterNotif,
                                      style: OutlinedButton.styleFrom(
                                        minimumSize: Size.zero,
                                        padding: EdgeInsets.zero,
                                        backgroundColor: modeFilter != 'semua'
                                            ? TemaAplikasi.biruUtama
                                            : null,
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(11),
                                        ),
                                      ),
                                      child: Image.asset(
                                        'assets/logo/setting.png',
                                        width: 18,
                                        height: 18,
                                        color: modeFilter != 'semua'
                                            ? Colors.white
                                            : (temaGelap
                                                ? TemaAplikasi.teksUtamaGelap
                                                : TemaAplikasi.teksUtamaTerang),
                                        colorBlendMode: BlendMode.srcIn,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            const SizedBox(height: 10),
                            HeaderNotifikasi(
                              jumlahBelumDibaca: jumlahBelumDibaca,
                              total: daftarTampil.length,
                            ),
                            const SizedBox(height: 12),
                            Expanded(
                              child: daftarTampil.isEmpty
                                  ? Center(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.notifications_off_outlined,
                                            size: 44,
                                            color: temaGelap
                                                ? TemaAplikasi.teksSekunderGelap
                                                : TemaAplikasi
                                                    .teksSekunderTerang,
                                          ),
                                          const SizedBox(height: 10),
                                          const Text(
                                            'Belum ada notifikasi pada filter ini.',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    )
                                  : ListView.separated(
                                      itemCount: daftarTampil.length,
                                      separatorBuilder: (_, _) =>
                                          const SizedBox(height: 8),
                                      itemBuilder: (_, i) {
                                        final notif = daftarTampil[i];
                                        final dipilih =
                                            idTerpilih.contains(notif.id);
                                        return KartuNotifikasi(
                                          notif: notif,
                                          modePilih: modePilih,
                                          terpilih: dipilih,
                                          saatTekanLama: () {
                                            HapticFeedback.mediumImpact();
                                            setModal(() {
                                              if (dipilih) {
                                                idTerpilih.remove(notif.id);
                                              } else {
                                                idTerpilih.add(notif.id);
                                              }
                                            });
                                          },
                                          saatTekan: modePilih
                                              ? () {
                                                  setModal(() {
                                                    if (dipilih) {
                                                      idTerpilih
                                                          .remove(notif.id);
                                                    } else {
                                                      idTerpilih.add(notif.id);
                                                    }
                                                  });
                                                }
                                              : null,
                                          saatKirimKode:
                                              notif.tipe == 'minta_kode'
                                                  ? () =>
                                                      _aksiKirimKodeDariNotifikasi(
                                                        ctx,
                                                        notif,
                                                      )
                                                  : null,
                                        );
                                      },
                                    ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
    // Tandai semua dibaca di SQLite & Supabase agar tidak muncul lagi setelah logout/login.
    await LayananToko.instansi.tandaiSemuaNotifikasiDibaca(peran: 'owner');
    await _muatSemuaData();
  }

  Future<void> _aksiKirimKodeDariNotifikasi(
    BuildContext sheetCtx,
    NotifikasiApp notif,
  ) async {
    Cabang? cabang;
    if (notif.cabangId != null && notif.cabangId!.isNotEmpty) {
      cabang = await DatabaseLokal.instansi.ambilCabangById(notif.cabangId!);
    }
    cabang ??= _cabangAktif;
    if (cabang == null || !mounted) return;
    final cabangTarget = cabang;

    // Ekstrak email karyawan jika ada di dalam tanda kurung pesan notifikasi
    final cocokEmail = RegExp(r'\(([^()]+@[^()]+)\)').firstMatch(notif.pesan);
    final emailTujuan = cocokEmail?.group(1)?.trim() ?? '';

    final subjek =
        'Kode Cabang ${ConfigAplikasi.namaAplikasi} - ${cabangTarget.nama}';
    final isi = 'Halo,\n\n'
        'Berikut Kode Cabang aktif untuk ${cabangTarget.nama}:\n'
        'Kode Cabang: ${cabangTarget.kodeCabang}\n\n'
        'Silakan masukkan kode tersebut pada halaman Login Karyawan di aplikasi ${ConfigAplikasi.namaAplikasi}.';

    if (!sheetCtx.mounted) return;
    await showDialog<void>(
      context: sheetCtx,
      builder: (dlgCtx) => AlertDialog(
        title: const Text('Kirim Ulang Kode Cabang'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(notif.pesan, style: const TextStyle(fontSize: 13)),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: TemaAplikasi.biruMuda,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    cabangTarget.nama,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: TemaAplikasi.biruTua,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    cabangTarget.kodeCabang,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 4,
                      color: TemaAplikasi.biruUtama,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: () async {
              await Clipboard.setData(
                ClipboardData(text: cabangTarget.kodeCabang),
              );
              if (!dlgCtx.mounted) return;
              Navigator.pop(dlgCtx);
              if (mounted) {
                NotifikasiPopup.tampilkan(
                  context,
                  'Kode Cabang ${cabangTarget.kodeCabang} berhasil disalin.',
                  tipe: TipePopup.sukses,
                );
              }
            },
            icon: const Icon(Icons.copy_rounded, size: 17),
            label: const Text('Salin'),
          ),
          if (emailTujuan.isNotEmpty)
            FilledButton.icon(
              onPressed: () async {
                Navigator.pop(dlgCtx);
                const kanalEmail = MethodChannel('pos_app/email');
                bool terkirim = false;
                try {
                  final res = await kanalEmail.invokeMethod<bool>('kirimEmail', {
                    'tujuan': emailTujuan,
                    'subjek': subjek,
                    'isi': isi,
                  });
                  terkirim = res == true;
                } catch (_) {}
                if (!terkirim) {
                  await SharePlus.instance.share(
                    ShareParams(subject: subjek, text: isi),
                  );
                }
              },
              icon: const Icon(Icons.mail_outline_rounded, size: 17),
              label: const Text('Kirim Email'),
            )
          else
            FilledButton.icon(
              onPressed: () async {
                Navigator.pop(dlgCtx);
                await SharePlus.instance.share(
                  ShareParams(subject: subjek, text: isi),
                );
              },
              icon: const Icon(Icons.share_rounded, size: 17),
              label: const Text('Bagikan'),
            ),
        ],
      ),
    );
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
      body: LatarPolaAplikasi(
        anak: Column(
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
                padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
                child: Row(
                  children: [
                    // Kiri: Logo OPOS adaptif tema
                    Image.asset(
                      ConfigAplikasi.logoUntukTema(temaGelap),
                      height: 30,
                      fit: BoxFit.contain,
                    ),
                    const SizedBox(width: 10),
                    // Tengah: Dropdown Brand & Cabang
                    Expanded(
                      child: InkWell(
                        onTap: _bukaSheetBrandCabang,
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          height: 42,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: temaGelap
                                ? const Color(0xFF1E3A5F)
                                : TemaAplikasi.biruMuda,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: warnaGaris),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.store_mall_directory_outlined,
                                size: 17,
                                color: temaGelap
                                    ? const Color(0xFF60A5FA)
                                    : TemaAplikasi.biruUtama,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  teksChipAktif,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: temaGelap
                                        ? const Color(0xFF93C5FD)
                                        : TemaAplikasi.biruTua,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 2),
                              Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: 18,
                                color: temaGelap
                                    ? const Color(0xFF60A5FA)
                                    : TemaAplikasi.biruUtama,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Kanan: Notifikasi
                    SizedBox(
                      width: 42,
                      height: 42,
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
                          child: Image.asset(
                            'assets/logo/notification.png',
                            width: 20,
                            height: 20,
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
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
                  saatRefresh: _sinkronAwalLatarBelakang,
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
