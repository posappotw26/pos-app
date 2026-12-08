import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../backend/data/database_lokal.dart';
import '../../backend/layanan/layanan_auth.dart';
import '../../config/config_aplikasi.dart';
import '../../config/tema_aplikasi.dart';
import '../komponen/kartu_kontainer.dart';
import '../staff/dashboard_staff.dart';

/// Halaman Login Staff menggunakan 6 karakter Kode Cabang.
/// Dilengkapi tombol Back dan fitur darurat "Minta Kode" ke Owner (wajib online).
class HalamanKodeStaff extends StatefulWidget {
  const HalamanKodeStaff({super.key});

  @override
  State<HalamanKodeStaff> createState() => _HalamanKodeStaffState();
}

class _HalamanKodeStaffState extends State<HalamanKodeStaff> {
  final TextEditingController _ctrlKode = TextEditingController();
  bool _sedangProses = false;
  bool _sedangMintaKode = false;

  @override
  void dispose() {
    _ctrlKode.dispose();
    super.dispose();
  }

  Future<void> _submitKode() async {
    final kode = _ctrlKode.text.trim().toUpperCase();
    if (kode.length != ConfigAplikasi.panjangKodeCabang) {
      _pesan('Masukkan tepat 6 karakter Kode Cabang.');
      return;
    }

    setState(() => _sedangProses = true);
    final hasil = await LayananAuth.instansi.masukStaffDenganKode(kode);
    if (!mounted) return;
    setState(() => _sedangProses = false);

    if (hasil.tipe == TipeHasilAuth.suksesDashboard &&
        hasil.brandStaff != null &&
        hasil.cabangStaff != null) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => DashboardStaff(
            brandAwal: hasil.brandStaff!,
            cabangAwal: hasil.cabangStaff!,
          ),
        ),
        (_) => false,
      );
      return;
    }

    _pesan(hasil.pesan ?? 'Kode Cabang tidak valid.');
  }

  /// Fitur darurat "Minta Kode":
  /// - Jika ada jejak cabang terakhir -> langsung kirim notifikasi ke Owner.
  /// - Jika baru install (tanpa jejak) -> minta input Email Karyawan terdaftar.
  Future<void> _aksiMintaKode() async {
    if (_sedangMintaKode) return;

    final jejakCabangId =
        await DatabaseLokal.instansi.ambilNilaiSesi('id_cabang_terakhir');
    final jejakNamaCabang =
        await DatabaseLokal.instansi.ambilNilaiSesi('nama_cabang_terakhir');
    if (!mounted) return;

    String? emailKaryawan;
    if (jejakCabangId == null || jejakCabangId.isEmpty) {
      final ctrlEmail = TextEditingController();
      emailKaryawan = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Minta Kode ke Owner'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Perangkat ini belum memiliki jejak cabang sebelumnya. Masukkan Email Karyawan yang didaftarkan Owner agar sistem dapat mengirim notifikasi ke Owner yang tepat.',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ctrlEmail,
                keyboardType: TextInputType.emailAddress,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Email Karyawan Terdaftar',
                  hintText: 'kasir@email.com',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, ctrlEmail.text.trim()),
              child: const Text('Kirim Permintaan'),
            ),
          ],
        ),
      );
      if (emailKaryawan == null || emailKaryawan.isEmpty) return;
    } else {
      final konfirmasi = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Minta Kode Cabang?'),
          content: Text(
            'Kirim notifikasi ke Owner bahwa perangkat kasir di "${jejakNamaCabang ?? "Cabang Terakhir"}" meminta Kode Cabang?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Kirim Sekarang'),
            ),
          ],
        ),
      );
      if (konfirmasi != true) return;
    }

    setState(() => _sedangMintaKode = true);
    final res = await LayananAuth.instansi.mintaKodeKeOwner(
      emailKaryawan: emailKaryawan,
    );
    if (!mounted) return;
    setState(() => _sedangMintaKode = false);
    _pesan(res.pesan ?? 'Permintaan diproses.');
  }

  void _pesan(String teks) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(teks), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    final temaGelap = Theme.of(context).brightness == Brightness.dark;
    final teksSekunder = temaGelap
        ? TemaAplikasi.teksSekunderGelap
        : TemaAplikasi.teksSekunderTerang;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Login Karyawan'),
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
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Masukkan Kode Cabang',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Minta 6 karakter Kode Cabang dari Owner untuk menghubungkan perangkat kasir ini ke cabang Anda (wajib online saat setup pertama).',
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 1.45,
                        color: teksSekunder,
                      ),
                    ),
                    const SizedBox(height: 20),
                    TextField(
                      controller: _ctrlKode,
                      textCapitalization: TextCapitalization.characters,
                      maxLength: ConfigAplikasi.panjangKodeCabang,
                      textAlign: TextAlign.center,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9]')),
                      ],
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 6,
                      ),
                      decoration: const InputDecoration(
                        hintText: 'A1B2C3',
                        counterText: '',
                      ),
                    ),
                    const SizedBox(height: 18),
                    ElevatedButton(
                      onPressed: _sedangProses ? null : _submitKode,
                      child: _sedangProses
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.3,
                                color: Colors.white,
                              ),
                            )
                          : const Text('Hubungkan Cabang'),
                    ),
                    const SizedBox(height: 10),
                    TextButton(
                      onPressed: _sedangMintaKode ? null : _aksiMintaKode,
                      child: _sedangMintaKode
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Minta Kode ke Owner (Darurat)'),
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
