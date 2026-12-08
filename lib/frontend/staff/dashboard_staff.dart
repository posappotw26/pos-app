import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';

import '../../backend/data/database_lokal.dart';
import '../../backend/layanan/layanan_auth.dart';
import '../../backend/layanan/layanan_kasir.dart';
import '../../backend/layanan/layanan_sync.dart';
import '../../backend/layanan/layanan_toko.dart';
import '../../backend/layanan/util_keamanan.dart';
import '../../backend/model/model_brand.dart';
import '../../backend/model/model_karyawan.dart';
import '../../backend/model/model_pengaturan.dart';
import '../../backend/model/model_transaksi.dart';
import '../../config/config_aplikasi.dart';
import '../../config/tema_aplikasi.dart';
import '../auth/halaman_masuk.dart';
import '../kasir/tampilan_kasir.dart';
import '../komponen/kartu_kontainer.dart';
import '../komponen/keypad_pin.dart';
import '../komponen/navbar_mengambang.dart';
import '../komponen/tombol_slide.dart';
import '../komponen/tumpukan_tab.dart';
import '../owner/halaman_laporan.dart';
import '../owner/halaman_produk.dart';
import '../owner/halaman_struk.dart';
import 'tab_akun_staff.dart';
import 'tab_home_staff.dart';

/// Dashboard Staff (HP Kasir) dengan kondisi default terkunci/blur + Slide "Buka Kasir".
/// Mendukung PIN pribadi Karyawan aktif & Super PIN Owner, jeda 10 menit reset kode, & mode offline.
class DashboardStaff extends StatefulWidget {
  const DashboardStaff({
    super.key,
    required this.brandAwal,
    required this.cabangAwal,
  });

  final Brand brandAwal;
  final Cabang cabangAwal;

  @override
  State<DashboardStaff> createState() => _DashboardStaffState();
}

class _DashboardStaffState extends State<DashboardStaff> {
  late Brand _brand;
  late Cabang _cabang;
  int _indeksTab = 1; // 0 = Mesin Kasir, 1 = Home (Default), 2 = Akun
  bool _terkunci = true;

  Karyawan? _karyawanBertugas;
  bool _modeSuperPinOwner = false;
  ShiftKasir? _shiftAktif;

  bool _sedangOnline = true;
  int _jumlahPendingSync = 0;
  String? _terakhirSync;
  List<NotifikasiApp> _notifikasi = [];

  // Jeda 10 menit saat Owner mengubah Kode Cabang
  int _sisaJedaKodeDetik = 0;
  Timer? _timerJedaKode;

  String get _namaKasirAktif => _modeSuperPinOwner
      ? 'Owner (Super PIN)'
      : (_karyawanBertugas?.nama ?? 'Kasir');

  @override
  void initState() {
    super.initState();
    _brand = widget.brandAwal;
    _cabang = widget.cabangAwal;
    _muatStatus();
    _sinkronLatarBelakangTanpaNotif();
  }

  Future<void> _sinkronLatarBelakangTanpaNotif() async {
    final lokal = DatabaseLokal.instansi;
    final kodeLokal =
        await lokal.ambilNilaiSesi('staff_kode_aktif') ?? _cabang.kodeCabang;
    final perangkatId =
        await lokal.ambilNilaiSesi('id_perangkat_unik') ?? 'perangkat-kasir';
    final hasil = await LayananSync.instansi.sinkronkanStaff(
      cabangId: _cabang.id,
      kodeLokal: kodeLokal,
      perangkatId: perangkatId,
    );
    if (!mounted) return;
    final cabangBaru = await lokal.ambilCabangById(_cabang.id);
    if (cabangBaru != null && mounted) {
      setState(() => _cabang = cabangBaru);
    }
    await _muatStatus();
    if (!mounted) return;
    if (hasil.status == StatusSyncStaff.cabangDihapus ||
        hasil.status == StatusSyncStaff.logoutPaksa) {
      await _autoLogoutDenganPesan(
        hasil.pesan ?? 'Cabang ini sudah tidak aktif / dihapus oleh Owner.',
      );
    } else if (hasil.status == StatusSyncStaff.kodeBerubah) {
      _mulaiCountdownJedaSepuluhMenit(hasil.waktuKodeDiubah ?? DateTime.now());
    }
  }

  Future<void> _bukaHalamanStaff(Widget halaman) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => halaman),
    );
    LayananToko.instansi.beritahuPerubahan();
    await _muatStatus();
  }

  @override
  void dispose() {
    _timerJedaKode?.cancel();
    super.dispose();
  }

  Future<void> _muatStatus() async {
    final lokal = DatabaseLokal.instansi;
    final online = await UtilKeamanan.cekKoneksiInternet();
    final pending = await lokal.hitungAntreanBelumTerkirim();
    final terakhir = await lokal.ambilNilaiSesi('terakhir_sync');
    final notifs = await lokal.ambilNotifikasi(
      peran: 'staff',
      cabangId: _cabang.id,
    );

    if (!mounted) return;
    setState(() {
      _sedangOnline = online;
      _jumlahPendingSync = pending;
      _terakhirSync = terakhir;
      _notifikasi = notifs;
    });
  }

  Future<void> _jalankanSinkronisasi() async {
    final lokal = DatabaseLokal.instansi;
    final kodeLokal =
        await lokal.ambilNilaiSesi('staff_kode_aktif') ?? _cabang.kodeCabang;
    final perangkatId =
        await lokal.ambilNilaiSesi('id_perangkat_unik') ?? 'perangkat-kasir';

    final hasil = await LayananSync.instansi.sinkronkanStaff(
      cabangId: _cabang.id,
      kodeLokal: kodeLokal,
      perangkatId: perangkatId,
    );

    if (!mounted) return;
    await _muatStatus();
    if (!mounted) return;

    if (hasil.status == StatusSyncStaff.cabangDihapus ||
        hasil.status == StatusSyncStaff.logoutPaksa) {
      await _autoLogoutDenganPesan(
        hasil.pesan ?? 'Cabang ini sudah tidak aktif / dihapus oleh Owner.',
      );
      return;
    }

    if (hasil.status == StatusSyncStaff.kodeBerubah) {
      _mulaiCountdownJedaSepuluhMenit(hasil.waktuKodeDiubah ?? DateTime.now());
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            hasil.pesan ??
                'Kode Cabang diubah Owner. Anda punya jeda 10 menit sebelum logout otomatis.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(hasil.pesan ?? 'Sinkronisasi selesai.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _mulaiCountdownJedaSepuluhMenit(DateTime waktuDiubah) {
    final batas = waktuDiubah.add(const Duration(minutes: 10));
    _timerJedaKode?.cancel();
    _timerJedaKode = Timer.periodic(const Duration(seconds: 1), (t) {
      final sisa = batas.difference(DateTime.now()).inSeconds;
      if (!mounted) {
        t.cancel();
        return;
      }
      if (sisa <= 0) {
        t.cancel();
        _autoLogoutDenganPesan(
          'Waktu jeda 10 menit setelah perubahan Kode Cabang telah habis. Silakan login kembali dengan kode terbaru dari Owner.',
        );
      } else {
        setState(() => _sisaJedaKodeDetik = sisa);
      }
    });
  }

  Future<void> _autoLogoutDenganPesan(String pesan) async {
    await LayananAuth.instansi.keluarStaff(paksaAbaikanOffline: true);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Sesi Cabang Berakhir'),
        content: Text(pesan),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Kembali ke Halaman Masuk'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const HalamanMasuk()),
      (_) => false,
    );
  }

  /// Menampilkan keypad PIN setelah tombol slide "Buka Kasir" digeser penuh.
  Future<void> _sheetBukaShiftPin() async {
    String pinInput = '';
    String? pesanError;
    bool memuat = false;

    final hasil = await showModalBottomSheet<HasilVerifikasiShift>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Buka Kasir',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Masukkan 4 digit PIN Karyawan atau 6 digit Super PIN Owner.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13),
                ),
                const SizedBox(height: 16),
                KeypadPin(
                  pinSaatIni: pinInput,
                  panjangPin: ConfigAplikasi.panjangPinOwner,
                  panjangDiterima: const [
                    ConfigAplikasi.panjangPinStaff,
                    ConfigAplikasi.panjangPinOwner,
                  ],
                  saatTambahAngka: (a) {
                    if (pinInput.length >= ConfigAplikasi.panjangPinOwner) {
                      return;
                    }
                    setModal(() {
                      pinInput += a;
                      pesanError = null;
                    });
                  },
                  saatHapusAngka: () {
                    if (pinInput.isEmpty) return;
                    setModal(() {
                      pinInput = pinInput.substring(0, pinInput.length - 1);
                    });
                  },
                  saatSubmit: () async {
                    setModal(() => memuat = true);
                    final cek = await LayananAuth.instansi.verifikasiPinShift(
                      cabangId: _cabang.id,
                      ownerId: _cabang.ownerId,
                      pinInput: pinInput,
                    );
                    if (!ctx.mounted) return;
                    if (cek.berhasil) {
                      Navigator.pop(ctx, cek);
                    } else {
                      setModal(() {
                        memuat = false;
                        pinInput = '';
                        pesanError = cek.pesan;
                      });
                    }
                  },
                  teksTombolSubmit: 'Buka Shift',
                  sedangMemuat: memuat,
                  pesanError: pesanError,
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (!mounted) return;

    if (hasil != null && hasil.berhasil) {
      final shift = await LayananKasir.instansi.mulaiShift(
        cabangId: _cabang.id,
        ownerId: _cabang.ownerId,
        karyawanId: hasil.karyawan?.id,
        namaKasir:
            hasil.apakahSuperPin ? 'Owner (Super PIN)' : hasil.karyawan!.nama,
        peran: hasil.apakahSuperPin ? 'owner' : 'staff',
      );
      if (!mounted) return;
      setState(() {
        _karyawanBertugas = hasil.karyawan;
        _modeSuperPinOwner = hasil.apakahSuperPin;
        _shiftAktif = shift;
        _terkunci = false;
      });
      await _sinkronLatarBelakangTanpaNotif();
    }
  }

  /// Akhiri Shift: 100% offline, mengembalikan layar ke kondisi blur tanpa logout cabang.
  Future<void> _akhiriShift() async {
    if (_shiftAktif != null) {
      await LayananKasir.instansi.akhiriShift(_shiftAktif!);
    }
    if (!mounted) return;
    setState(() {
      _shiftAktif = null;
      _karyawanBertugas = null;
      _modeSuperPinOwner = false;
      _terkunci = true;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Shift diakhiri. Layar kasir dikunci untuk shift berikutnya.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _logoutCabang() async {
    final res = await LayananAuth.instansi.keluarStaff();
    if (!mounted) return;

    if (res.tipe == TipeHasilAuth.butuhSyncDulu) {
      final tetap = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Data Offline Belum Tersinkron'),
          content: Text(res.pesan ?? ''),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: TextButton.styleFrom(
                foregroundColor: TemaAplikasi.merahBahaya,
              ),
              child: const Text('Tetap Logout'),
            ),
          ],
        ),
      );
      if (tetap != true) return;
      await LayananAuth.instansi.keluarStaff(paksaAbaikanOffline: true);
    }

    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const HalamanMasuk()),
      (_) => false,
    );
  }

  void _bukaNotifikasiStaff() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Notifikasi • ${_cabang.nama}',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              if (_notifikasi.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Center(child: Text('Belum ada notifikasi cabang.')),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 320),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: _notifikasi.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final n = _notifikasi[i];
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          n.judul,
                          style: const TextStyle(fontWeight: FontWeight.w700),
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
      ),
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

    return Scaffold(
      extendBody: true,
      body: Stack(
        children: [
          Column(
            children: [
              // Header 2 Layer Sisi Staff (Kiri statis Brand & Cabang + Kasir aktif, Kanan Notifikasi)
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
                        const Text(
                          ConfigAplikasi.namaAplikasi,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(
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
                                  border: Border.all(color: warnaGaris),
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${_brand.nama} • ${_cabang.nama}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                        color: TemaAplikasi.biruTua,
                                      ),
                                    ),
                                    Text(
                                      _terkunci
                                          ? 'Kasir Terkunci'
                                          : 'Bertugas: $_namaKasirAktif',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 11),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            SizedBox(
                              width: 44,
                              height: 44,
                              child: OutlinedButton(
                                onPressed: _bukaNotifikasiStaff,
                                style: OutlinedButton.styleFrom(
                                  minimumSize: Size.zero,
                                  padding: EdgeInsets.zero,
                                  side: BorderSide(color: warnaGaris),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                child: const Icon(
                                  Icons.notifications_outlined,
                                  size: 21,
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

              if (_sisaJedaKodeDetik > 0)
                Container(
                  width: double.infinity,
                  color: TemaAplikasi.oranyePeringatan,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Text(
                    'Kode cabang diubah Owner. Selesaikan transaksi dalam ${(_sisaJedaKodeDetik ~/ 60).toString().padLeft(2, "0")}:${(_sisaJedaKodeDetik % 60).toString().padLeft(2, "0")} sebelum logout otomatis.',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                  ),
                ),

              // Konten 3 Tab Staff
              Expanded(
                child: TumpukanTab(
                  indeks: _indeksTab,
                  anak: [
                    TampilanKasir(
                      brand: _brand,
                      cabang: _cabang,
                      ownerId: _cabang.ownerId,
                      namaKasir: _namaKasirAktif,
                      peranKasir: _modeSuperPinOwner ? 'owner' : 'staff',
                      aktifDiTab: _indeksTab == 0,
                      shiftAktif: _shiftAktif,
                      saatTransaksiSelesai: _muatStatus,
                    ),
                    TabHomeStaff(
                      namaKasir: _namaKasirAktif,
                      brand: _brand,
                      cabang: _cabang,
                      shiftAktif: _shiftAktif,
                      saatBukaRiwayat: () => _bukaHalamanStaff(
                        HalamanLaporan(
                          ownerId: _cabang.ownerId,
                          brand: _brand,
                          cabangAktif: _cabang,
                          modeStaffHanyaRiwayat: true,
                        ),
                      ),
                      saatBukaStatusProduk: () => _bukaHalamanStaff(
                        HalamanProduk(
                          ownerId: _cabang.ownerId,
                          brand: _brand,
                          cabangAktif: _cabang,
                          modeStaffHanyaStatus: true,
                        ),
                      ),
                      saatBukaPrinter: () => _bukaHalamanStaff(
                        HalamanStruk(
                          ownerId: _cabang.ownerId,
                          brand: _brand,
                          cabang: _cabang,
                          modeStaffHanyaPrinter: true,
                        ),
                      ),
                    ),
                    TabAkunStaff(
                      namaKasir: _namaKasirAktif,
                      emailKasir: _karyawanBertugas?.email ?? '',
                      brand: _brand,
                      cabang: _cabang,
                      sedangOnline: _sedangOnline,
                      jumlahPendingSync: _jumlahPendingSync,
                      terakhirSync: _terakhirSync,
                      saatSinkronisasi: _jalankanSinkronisasi,
                      saatBukaPrinter: () => _bukaHalamanStaff(
                        HalamanStruk(
                          ownerId: _cabang.ownerId,
                          brand: _brand,
                          cabang: _cabang,
                          modeStaffHanyaPrinter: true,
                        ),
                      ),
                      saatAkhiriShift: _akhiriShift,
                      saatLogout: _logoutCabang,
                    ),
                  ],
                ),
              ),
            ],
          ),

          // OVERLAY LAYAR BLUR + TOMBOL SLIDE "BUKA KASIR" (fade mulus saat buka/tutup shift)
          Positioned.fill(
            child: IgnorePointer(
              ignoring: !_terkunci,
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 400),
                curve: Curves.easeOut,
                opacity: _terkunci ? 1 : 0,
                child: BackdropFilter(
                  filter: ImageFilter.blur(
                    sigmaX: _terkunci ? 10 : 0,
                    sigmaY: _terkunci ? 10 : 0,
                  ),
                  child: Container(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? TemaAplikasi.latarGelap.withValues(alpha: 0.74)
                        : Colors.white.withValues(alpha: 0.72),
                    padding: const EdgeInsets.all(24),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: KartuKontainer(
                        padding: const EdgeInsets.all(24),
                        anak: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: const BoxDecoration(
                                color: TemaAplikasi.biruMuda,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.lock_outline_rounded,
                                size: 34,
                                color: TemaAplikasi.biruUtama,
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              '${_brand.nama} • ${_cabang.nama}',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Geser tombol di bawah lalu masukkan PIN Karyawan (atau Super PIN Owner) untuk membuka kasir.',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 13.5, height: 1.4),
                            ),
                            const SizedBox(height: 22),

                            // Tombol Slide "Buka Kasir" (geser penuh lalu keypad PIN muncul)
                            TombolSlide(
                              label: 'Geser untuk Buka Kasir',
                              saatSelesai: _sheetBukaShiftPin,
                            ),
                            const SizedBox(height: 12),
                            TextButton(
                              onPressed: _logoutCabang,
                              child: const Text('Keluar / Ganti Cabang'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            ),
            ),
        ],
      ),
      bottomNavigationBar: _terkunci
          ? null
          : NavbarMengambang(
              indeksAktif: _indeksTab,
              saatDipilih: (i) {
                setState(() => _indeksTab = i);
                _muatStatus();
              },
            ),
    );
  }
}
