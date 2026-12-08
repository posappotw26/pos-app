import 'dart:async';

import 'package:flutter/material.dart';

import '../../backend/layanan/layanan_auth.dart';
import '../../config/config_aplikasi.dart';
import 'keypad_pin.dart';

/// Menampilkan dialog verifikasi PIN Owner (dengan Progressive Cooldown persisten di SQLite).
/// Digunakan untuk konfirmasi Hapus Brand/Cabang & Void Transaksi.
Future<bool> tampilkanDialogPinOwner(
  BuildContext context, {
  required String judul,
  required String deskripsi,
}) async {
  final hasil = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => _SheetPinOwner(
      judul: judul,
      deskripsi: deskripsi,
    ),
  );
  return hasil == true;
}

class _SheetPinOwner extends StatefulWidget {
  const _SheetPinOwner({
    required this.judul,
    required this.deskripsi,
  });

  final String judul;
  final String deskripsi;

  @override
  State<_SheetPinOwner> createState() => _SheetPinOwnerState();
}

class _SheetPinOwnerState extends State<_SheetPinOwner> {
  String _pin = '';
  bool _memuat = false;
  int _sisaCooldown = 0;
  String? _error;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _muatCooldown();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _muatCooldown() async {
    final status = await LayananAuth.instansi.ambilCooldownOwner();
    if (!mounted) return;
    final sisa = status.sisaDetik();
    setState(() {
      _sisaCooldown = sisa;
      if (sisa > 0) {
        _error = 'Tunggu $sisa detik sebelum mencoba kembali.';
      }
    });
    if (sisa > 0) _mulaiTimer(status.waktuSelesaiMs);
  }

  void _mulaiTimer(int waktuSelesaiMs) {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      final selisih = waktuSelesaiMs - DateTime.now().millisecondsSinceEpoch;
      final sisa = selisih <= 0 ? 0 : (selisih / 1000).ceil();
      if (!mounted) {
        t.cancel();
        return;
      }
      if (sisa <= 0) {
        t.cancel();
        setState(() {
          _sisaCooldown = 0;
          _error = null;
        });
      } else {
        setState(() {
          _sisaCooldown = sisa;
          _error = 'Terlalu banyak percobaan salah. Tunggu $sisa detik.';
        });
      }
    });
  }

  Future<void> _submit() async {
    if (_pin.length != ConfigAplikasi.panjangPinOwner || _sisaCooldown > 0) {
      return;
    }
    setState(() {
      _memuat = true;
      _error = null;
    });

    final respon = await LayananAuth.instansi.verifikasiPinOwner(
      _pin,
      aktifkanSesi: false,
    );
    if (!mounted) return;

    if (respon.tipe == TipeHasilAuth.suksesDashboard) {
      Navigator.pop(context, true);
      return;
    }

    final cooldown = respon.cooldown;
    final sisa = cooldown?.sisaDetik() ?? 0;
    setState(() {
      _memuat = false;
      _pin = '';
      _sisaCooldown = sisa;
      _error = respon.pesan ?? 'PIN Owner salah.';
    });
    if (sisa > 0 && cooldown != null) {
      _mulaiTimer(cooldown.waktuSelesaiMs);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          4,
          20,
          MediaQuery.of(context).viewInsets.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.judul,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              widget.deskripsi,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13.5, height: 1.4),
            ),
            const SizedBox(height: 18),
            KeypadPin(
              pinSaatIni: _pin,
              panjangPin: ConfigAplikasi.panjangPinOwner,
              saatTambahAngka: (a) {
                if (_pin.length >= ConfigAplikasi.panjangPinOwner) return;
                setState(() => _pin += a);
              },
              saatHapusAngka: () {
                if (_pin.isEmpty) return;
                setState(() => _pin = _pin.substring(0, _pin.length - 1));
              },
              saatSubmit: _submit,
              teksTombolSubmit: 'Verifikasi PIN Owner',
              sedangMemuat: _memuat,
              sisaCooldownDetik: _sisaCooldown,
              pesanError: _error,
            ),
          ],
        ),
      ),
    );
  }
}
