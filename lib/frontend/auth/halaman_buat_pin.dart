import 'package:flutter/material.dart';

import '../../backend/layanan/layanan_auth.dart';
import '../../backend/model/profil_owner.dart';
import '../../config/config_aplikasi.dart';
import '../../config/tema_aplikasi.dart';
import '../komponen/kartu_kontainer.dart';
import '../komponen/keypad_pin.dart';
import '../owner/dashboard_owner.dart';

/// Halaman Buat PIN Owner (6 digit) & Konfirmasi PIN.
/// Digunakan untuk pendaftaran baru, akun lama terputus, maupun reset Lupa PIN.
class HalamanBuatPin extends StatefulWidget {
  const HalamanBuatPin({
    super.key,
    required this.profil,
    this.modeReset = false,
  });

  final ProfilOwner profil;
  final bool modeReset;

  @override
  State<HalamanBuatPin> createState() => _HalamanBuatPinState();
}

class _HalamanBuatPinState extends State<HalamanBuatPin> {
  String _pinPertama = '';
  String _pinKonfirmasi = '';
  bool _tahapKonfirmasi = false;
  bool _sedangSimpan = false;
  String? _pesanError;

  String get _pinAktif => _tahapKonfirmasi ? _pinKonfirmasi : _pinPertama;

  void _tambahAngka(String angka) {
    if (_pinAktif.length >= ConfigAplikasi.panjangPinOwner) return;
    setState(() {
      _pesanError = null;
      if (_tahapKonfirmasi) {
        _pinKonfirmasi += angka;
      } else {
        _pinPertama += angka;
      }
    });
  }

  void _hapusAngka() {
    if (_pinAktif.isEmpty) return;
    setState(() {
      _pesanError = null;
      if (_tahapKonfirmasi) {
        _pinKonfirmasi = _pinKonfirmasi.substring(0, _pinKonfirmasi.length - 1);
      } else {
        _pinPertama = _pinPertama.substring(0, _pinPertama.length - 1);
      }
    });
  }

  Future<void> _submitPin() async {
    if (!_tahapKonfirmasi) {
      if (_pinPertama.length < ConfigAplikasi.panjangPinOwner) return;
      setState(() {
        _tahapKonfirmasi = true;
        _pinKonfirmasi = '';
        _pesanError = null;
      });
      return;
    }

    if (_pinKonfirmasi != _pinPertama) {
      setState(() {
        _pinKonfirmasi = '';
        _pesanError = 'Konfirmasi PIN tidak cocok. Silakan ulangi.';
      });
      return;
    }

    setState(() {
      _sedangSimpan = true;
      _pesanError = null;
    });

    final hasil = await LayananAuth.instansi.simpanPinBaru(
      profil: widget.profil,
      pinBaru: _pinPertama,
    );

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

    setState(() {
      _sedangSimpan = false;
      _pesanError = hasil.pesan ?? 'Gagal menyimpan PIN.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final temaGelap = Theme.of(context).brightness == Brightness.dark;
    final teksSekunder = temaGelap
        ? TemaAplikasi.teksSekunderGelap
        : TemaAplikasi.teksSekunderTerang;

    final judul = widget.modeReset
        ? (_tahapKonfirmasi ? 'Konfirmasi PIN Baru' : 'Buat PIN Baru')
        : (_tahapKonfirmasi ? 'Konfirmasi PIN Owner' : 'Buat PIN Owner');

    final subjudul = _tahapKonfirmasi
        ? 'Masukkan kembali 6 digit PIN yang sama untuk konfirmasi.'
        : 'PIN 6 digit digunakan untuk masuk cepat (termasuk offline) dan verifikasi tindakan penting.';

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.modeReset ? 'Reset PIN Owner' : 'Keamanan Akun'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            if (_tahapKonfirmasi && !_sedangSimpan) {
              setState(() {
                _tahapKonfirmasi = false;
                _pinKonfirmasi = '';
                _pesanError = null;
              });
            } else {
              Navigator.of(context).pop();
            }
          },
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
                      judul,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      widget.profil.email,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: temaGelap
                            ? const Color(0xFF60A5FA)
                            : TemaAplikasi.biruUtama,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      subjudul,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 1.4,
                        color: teksSekunder,
                      ),
                    ),
                    const SizedBox(height: 22),
                    KeypadPin(
                      pinSaatIni: _pinAktif,
                      saatTambahAngka: _tambahAngka,
                      saatHapusAngka: _hapusAngka,
                      saatSubmit: _submitPin,
                      teksTombolSubmit: _tahapKonfirmasi
                          ? 'Simpan & Masuk'
                          : 'Lanjut Konfirmasi',
                      sedangMemuat: _sedangSimpan,
                      pesanError: _pesanError,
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
