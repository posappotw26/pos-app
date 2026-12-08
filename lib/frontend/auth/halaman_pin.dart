import 'dart:async';

import 'package:flutter/material.dart';

import '../../backend/layanan/layanan_auth.dart';
import '../../backend/model/profil_owner.dart';
import '../../config/config_aplikasi.dart';
import '../../config/tema_aplikasi.dart';
import '../komponen/kartu_kontainer.dart';
import '../komponen/keypad_pin.dart';
import '../owner/dashboard_owner.dart';
import 'halaman_buat_pin.dart';

/// Halaman Login PIN Owner (berjalan offline maupun online).
/// Dilengkapi tombol Back, Progressive Cooldown persisten, dan tombol Lupa PIN.
class HalamanPin extends StatefulWidget {
  const HalamanPin({
    super.key,
    required this.profil,
  });

  final ProfilOwner profil;

  @override
  State<HalamanPin> createState() => _HalamanPinState();
}

class _HalamanPinState extends State<HalamanPin> {
  String _pinInput = '';
  bool _sedangProses = false;
  bool _sedangLupaPin = false;
  int _sisaCooldown = 0;
  String? _pesanError;
  Timer? _timerCooldown;

  @override
  void initState() {
    super.initState();
    _muatStatusCooldown();
  }

  @override
  void dispose() {
    _timerCooldown?.cancel();
    super.dispose();
  }

  Future<void> _muatStatusCooldown() async {
    final status = await LayananAuth.instansi.ambilCooldownOwner();
    if (!mounted) return;
    final sisa = status.sisaDetik();
    setState(() {
      _sisaCooldown = sisa;
      if (sisa > 0) {
        _pesanError =
            'Percobaan PIN ditahan sementara. Coba lagi dalam $sisa detik.';
      }
    });
    if (sisa > 0) {
      _mulaiHitungMundur(status.waktuSelesaiMs);
    }
  }

  void _mulaiHitungMundur(int waktuSelesaiMs) {
    _timerCooldown?.cancel();
    _timerCooldown = Timer.periodic(const Duration(seconds: 1), (timer) {
      final selisihMs = waktuSelesaiMs - DateTime.now().millisecondsSinceEpoch;
      final sisa = selisihMs <= 0 ? 0 : (selisihMs / 1000).ceil();

      if (!mounted) {
        timer.cancel();
        return;
      }

      if (sisa <= 0) {
        timer.cancel();
        setState(() {
          _sisaCooldown = 0;
          _pesanError = null;
        });
      } else {
        setState(() {
          _sisaCooldown = sisa;
          _pesanError =
              'Terlalu banyak percobaan salah. Tunggu $sisa detik untuk mencoba lagi.';
        });
      }
    });
  }

  void _tambahAngka(String angka) {
    if (_pinInput.length >= ConfigAplikasi.panjangPinOwner) return;
    setState(() {
      _pinInput += angka;
      if (_sisaCooldown <= 0) {
        _pesanError = null;
      }
    });
  }

  void _hapusAngka() {
    if (_pinInput.isEmpty) return;
    setState(() {
      _pinInput = _pinInput.substring(0, _pinInput.length - 1);
    });
  }

  Future<void> _verifikasiPin() async {
    if (_pinInput.length != ConfigAplikasi.panjangPinOwner ||
        _sisaCooldown > 0) {
      return;
    }

    setState(() {
      _sedangProses = true;
      _pesanError = null;
    });

    final hasil = await LayananAuth.instansi.verifikasiPinOwner(_pinInput);
    if (!mounted) return;

    if (hasil.tipe == TipeHasilAuth.suksesDashboard && hasil.profil != null) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => DashboardOwner(profilAwal: hasil.profil!),
        ),
        (_) => false,
      );
      return;
    }

    final cooldown = hasil.cooldown;
    final sisa = cooldown?.sisaDetik() ?? 0;

    setState(() {
      _sedangProses = false;
      _pinInput = '';
      _sisaCooldown = sisa;
      _pesanError = hasil.pesan ?? 'PIN salah.';
    });

    if (sisa > 0 && cooldown != null) {
      _mulaiHitungMundur(cooldown.waktuSelesaiMs);
    }
  }

  Future<void> _prosesLupaPin() async {
    if (_sedangLupaPin || _sedangProses) return;

    setState(() {
      _sedangLupaPin = true;
      _pesanError = null;
    });

    final hasil = await LayananAuth.instansi.verifikasiLupaPinGoogle();
    if (!mounted) return;

    setState(() => _sedangLupaPin = false);

    if (hasil.tipe == TipeHasilAuth.dibatalkan) return;

    if (hasil.tipe == TipeHasilAuth.perluBuatPin && hasil.profil != null) {
      _timerCooldown?.cancel();
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => HalamanBuatPin(
            profil: hasil.profil!,
            modeReset: true,
          ),
        ),
      );
      return;
    }

    setState(() {
      _pesanError = hasil.pesan ?? 'Verifikasi Google gagal.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final temaGelap = Theme.of(context).brightness == Brightness.dark;
    final teksSekunder = temaGelap
        ? TemaAplikasi.teksSekunderGelap
        : TemaAplikasi.teksSekunderTerang;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Masuk dengan PIN'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          tooltip: 'Kembali ke Halaman Masuk',
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: KartuKontainer(
                padding: const EdgeInsets.all(22),
                anak: Column(
                  children: [
                    Text(
                      'Halo, ${widget.profil.nama}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      widget.profil.email,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13.5,
                        color: teksSekunder,
                      ),
                    ),
                    const SizedBox(height: 20),
                    KeypadPin(
                      pinSaatIni: _pinInput,
                      saatTambahAngka: _tambahAngka,
                      saatHapusAngka: _hapusAngka,
                      saatSubmit: _verifikasiPin,
                      teksTombolSubmit: 'Masuk',
                      sedangMemuat: _sedangProses,
                      sisaCooldownDetik: _sisaCooldown,
                      pesanError: _pesanError,
                    ),
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: _sedangLupaPin ? null : _prosesLupaPin,
                      child: _sedangLupaPin
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text(
                              'Lupa PIN? Verifikasi Ulang Google',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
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
