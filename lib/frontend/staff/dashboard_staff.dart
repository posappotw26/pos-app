import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
import '../komponen/dialog_ringkasan_shift.dart';
import '../komponen/kartu_kontainer.dart';
import '../komponen/kartu_notifikasi.dart';
import '../komponen/keypad_pin.dart';
import '../komponen/latar_pola_aplikasi.dart';
import '../komponen/navbar_mengambang.dart';
import '../komponen/notifikasi_popup.dart';
import '../komponen/tombol_slide.dart';
import '../komponen/tumpukan_tab.dart';
import '../owner/halaman_laporan.dart';
import '../owner/halaman_produk.dart';
import '../owner/halaman_struk.dart';
import 'tab_akun_staff.dart';
import 'tab_home_staff.dart';

/// Dashboard Staff (HP Kasir) dengan kondisi default terkunci/blur + Slide "Buka Kasir".
/// Mendukung PIN pribadi Karyawan aktif (4 digit), jeda 10 menit reset kode, & mode offline.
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

class _DashboardStaffState extends State<DashboardStaff>
    with WidgetsBindingObserver {
  late Brand _brand;
  late Cabang _cabang;
  int _indeksTab = 1; // 0 = Mesin Kasir, 1 = Home (Default), 2 = Akun
  bool _terkunci = true;

  Karyawan? _karyawanBertugas;
  ShiftKasir? _shiftAktif;

  bool _sedangOnline = true;
  bool _sedangAutoSync = false;
  Timer? _timerPantauKoneksi;
  int _jumlahPendingSync = 0;
  String? _terakhirSync;
  List<NotifikasiApp> _notifikasi = [];

  // Jeda 10 menit saat Owner mengubah Kode Cabang
  int _sisaJedaKodeDetik = 0;
  Timer? _timerJedaKode;

  String get _namaKasirAktif => _karyawanBertugas?.nama ?? 'Kasir';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _brand = widget.brandAwal;
    _cabang = widget.cabangAwal;
    _muatStatus();
    _sinkronLatarBelakangTanpaNotif();
    _mulaiPantauKoneksiOtomatis();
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
        await _sinkronLatarBelakangTanpaNotif();
      } finally {
        _sedangAutoSync = false;
      }
    }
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
    WidgetsBinding.instance.removeObserver(this);
    _timerPantauKoneksi?.cancel();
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
      NotifikasiPopup.tampilkan(
        context,
        hasil.pesan ??
            'Kode Cabang diubah Owner. Anda punya jeda 10 menit sebelum logout otomatis.',
        tipe: TipePopup.peringatan,
        durasi: const Duration(seconds: 5),
      );
      return;
    }

    NotifikasiPopup.tampilkan(
      context,
      hasil.pesan ?? 'Sinkronisasi selesai.',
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
                  'Masukkan 4 digit PIN Karyawan untuk memulai shift.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13),
                ),
                const SizedBox(height: 16),
                KeypadPin(
                  pinSaatIni: pinInput,
                  panjangPin: ConfigAplikasi.panjangPinStaff,
                  saatTambahAngka: (a) {
                    if (pinInput.length >= ConfigAplikasi.panjangPinStaff) {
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

    if (hasil != null && hasil.berhasil && hasil.karyawan != null) {
      final shift = await LayananKasir.instansi.mulaiShift(
        cabangId: _cabang.id,
        ownerId: _cabang.ownerId,
        karyawanId: hasil.karyawan!.id,
        namaKasir: hasil.karyawan!.nama,
        peran: 'staff',
      );
      if (!mounted) return;
      setState(() {
        _karyawanBertugas = hasil.karyawan;
        _shiftAktif = shift;
        _terkunci = false;
      });
      await _sinkronLatarBelakangTanpaNotif();
    }
  }

  /// Akhiri Shift: tampilkan ulasan ringkasan shift dulu, lalu jika OK akhiri shift
  /// dan kembalikan layar ke kondisi terkunci (slide untuk buka kasir).
  Future<void> _akhiriShift() async {
    if (_shiftAktif != null) {
      final ringkasan = await LayananKasir.instansi.hitungRingkasanShift(
        _shiftAktif!,
      );
      if (!mounted) return;
      final konfirmasi = await tampilkanDialogRingkasanShift(
        context: context,
        shift: _shiftAktif!,
        ringkasan: ringkasan,
        adalahStaff: true,
      );
      if (!konfirmasi || !mounted) return;
      await LayananKasir.instansi.akhiriShift(_shiftAktif!);
    }
    if (!mounted) return;
    setState(() {
      _shiftAktif = null;
      _karyawanBertugas = null;
      _terkunci = true;
    });
    NotifikasiPopup.tampilkan(
      context,
      'Shift diakhiri. Layar kasir dikunci untuk shift berikutnya.',
      tipe: TipePopup.info,
    );
  }

  Future<void> _logoutCabang() async {
    final konfirmasi = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar dari Cabang?'),
        content: Text(
          'Apakah Anda yakin ingin keluar dari cabang ${_cabang.nama}? Anda perlu memasukkan Kode Cabang lagi untuk masuk kembali.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: TemaAplikasi.merahBahaya,
            ),
            child: const Text('Ya, Keluar'),
          ),
        ],
      ),
    );
    if (konfirmasi != true || !mounted) return;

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
    // Salin kondisi "belum dibaca" agar penanda tetap tampil selama sheet terbuka.
    final daftarTampil = List<NotifikasiApp>.from(_notifikasi);
    final idTerpilih = <String>{};

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      isDismissible: true,
      enableDrag: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.25),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) {
          final modePilih = idTerpilih.isNotEmpty;
          final jumlahBelumDibaca =
              daftarTampil.where((n) => !n.sudahDibaca).length;
          final temaGelap = Theme.of(ctx).brightness == Brightness.dark;
          final warnaLatarSheet = temaGelap
              ? TemaAplikasi.permukaanGelap
              : TemaAplikasi.permukaanTerang;
          final warnaGarisSheet =
              temaGelap ? TemaAplikasi.garisGelap : TemaAplikasi.garisTerang;

          return BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
            child: Column(
              children: [
                // 30% area atas blur — ketuk untuk menutup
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
                                        daftarTampil.removeWhere(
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
                                  const Expanded(
                                    child: Text(
                                      'Notifikasi Cabang',
                                      style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            const SizedBox(height: 4),
                            Text(
                              _cabang.nama,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: TemaAplikasi.biruUtama,
                              ),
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
                                            'Belum ada notifikasi cabang.',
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
    ).then((_) async {
      await LayananToko.instansi.tandaiSemuaNotifikasiDibaca(
        peran: 'staff',
        cabangId: _cabang.id,
      );
      if (mounted) await _muatStatus();
    });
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
      body: LatarPolaAplikasi(
        anak: Stack(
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
                    padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
                    child: Row(
                      children: [
                        Image.asset(
                          ConfigAplikasi.logoUntukTema(temaGelap),
                          height: 30,
                          fit: BoxFit.contain,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Container(
                            constraints: const BoxConstraints(minHeight: 42),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: temaGelap
                                  ? const Color(0xFF1E3A5F)
                                  : TemaAplikasi.biruMuda,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: warnaGaris),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${_brand.nama} • ${_cabang.nama}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    height: 1.15,
                                    fontWeight: FontWeight.w800,
                                    color: temaGelap
                                        ? const Color(0xFF93C5FD)
                                        : TemaAplikasi.biruTua,
                                  ),
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  _terkunci
                                      ? 'Kasir Terkunci'
                                      : 'Bertugas: $_namaKasirAktif',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    height: 1.15,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 42,
                          height: 42,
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
                            child: Badge(
                              isLabelVisible: _notifikasi
                                  .any((n) => !n.sudahDibaca),
                              label: Text(
                                '${_notifikasi.where((n) => !n.sudahDibaca).length}',
                              ),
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
                      peranKasir: 'staff',
                      aktifDiTab: _indeksTab == 0,
                      shiftAktif: _shiftAktif,
                      saatTransaksiSelesai: _muatStatus,
                    ),
                    TabHomeStaff(
                      saatRefresh: _sinkronLatarBelakangTanpaNotif,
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
                          namaKasirFilter: _namaKasirAktif,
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
                              'Geser tombol di bawah lalu masukkan 4 digit PIN Karyawan untuk membuka kasir.',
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
