import 'package:flutter/material.dart';

import '../../backend/data/database_lokal.dart';
import '../../backend/layanan/layanan_auth.dart';
import '../../backend/model/profil_owner.dart';
import '../../config/config_aplikasi.dart';
import '../../config/tema_aplikasi.dart';
import '../komponen/kartu_kontainer.dart';
import '../owner/dashboard_owner.dart';
import 'halaman_buat_pin.dart';
import 'halaman_kode_staff.dart';
import 'halaman_layar_pelanggan.dart';
import 'halaman_pin.dart';

/// Halaman Masuk dinamis berdasarkan kondisi SQLite lokal:
/// - SQLite kosong: Login dengan Google + Login dengan Kode (Karyawan).
/// - SQLite terisi: Login dengan PIN (Owner) + email tersimpan,
///   Masuk dengan Google / Ganti Akun, + Login dengan Kode (Karyawan).
/// - Dilengkapi pintasan mode Layar Pelanggan (Mirror 2 Device).
class HalamanMasuk extends StatefulWidget {
  const HalamanMasuk({super.key});

  @override
  State<HalamanMasuk> createState() => _HalamanMasukState();
}

class _HalamanMasukState extends State<HalamanMasuk> {
  ProfilOwner? _profilTersimpan;
  bool _sedangMuatAwal = true;
  bool _sedangLoginGoogle = false;

  bool get _adaAkunOwnerLengkap =>
      _profilTersimpan != null && _profilTersimpan!.sudahAdaPin;

  @override
  void initState() {
    super.initState();
    _muatProfilLokal();
  }

  Future<void> _muatProfilLokal() async {
    final profil = await DatabaseLokal.instansi.ambilProfilOwner();
    if (!mounted) return;
    setState(() {
      _profilTersimpan = profil;
      _sedangMuatAwal = false;
    });
  }

  Future<void> _aksiLoginGoogle() async {
    if (_sedangLoginGoogle) return;
    setState(() => _sedangLoginGoogle = true);

    final hasil = await LayananAuth.instansi.masukDenganGoogle();
    if (!mounted) return;

    setState(() => _sedangLoginGoogle = false);

    switch (hasil.tipe) {
      case TipeHasilAuth.dibatalkan:
        return;
      case TipeHasilAuth.suksesDashboard:
        if (hasil.profil != null) {
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(
              builder: (_) => DashboardOwner(profilAwal: hasil.profil!),
            ),
            (_) => false,
          );
        }
        return;
      case TipeHasilAuth.perluBuatPin:
        if (hasil.profil != null) {
          await Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => HalamanBuatPin(profil: hasil.profil!),
            ),
          );
          _muatProfilLokal();
        }
        return;
      case TipeHasilAuth.butuhSyncDulu:
        _tampilkanDialogPeringatan(
          judul: 'Sinkronisasi Diperlukan',
          isi: hasil.pesan ??
              'Masih ada data offline belum tersinkron dari akun sebelumnya.',
        );
        return;
      case TipeHasilAuth.gagal:
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(hasil.pesan ?? 'Login Google gagal.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
    }
  }

  Future<void> _bukaLoginPin() async {
    if (_profilTersimpan == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => HalamanPin(profil: _profilTersimpan!),
      ),
    );
    _muatProfilLokal();
  }

  void _bukaLoginKodeStaff() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const HalamanKodeStaff()),
    );
  }

  void _bukaLayarPelanggan() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const HalamanLayarPelanggan()),
    );
  }

  void _tampilkanDialogPeringatan({
    required String judul,
    required String isi,
  }) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(judul),
        content: Text(isi),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Mengerti'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final temaGelap = Theme.of(context).brightness == Brightness.dark;
    final teksSekunder = temaGelap
        ? TemaAplikasi.teksSekunderGelap
        : TemaAplikasi.teksSekunderTerang;

    return Scaffold(
      body: SafeArea(
        child: _sedangMuatAwal
            ? const Center(child: CircularProgressIndicator())
            : LayoutBuilder(
                builder: (context, batas) {
                  return SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: batas.maxHeight - 40,
                      ),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 460),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                ConfigAplikasi.namaAplikasi,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 30,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.3,
                                  color: temaGelap
                                      ? const Color(0xFF60A5FA)
                                      : TemaAplikasi.biruUtama,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Aplikasi Kasir Modern & Offline-First',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 14.5,
                                  color: teksSekunder,
                                ),
                              ),
                              const SizedBox(height: 28),

                              KartuKontainer(
                                padding: const EdgeInsets.all(22),
                                anak: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      _adaAkunOwnerLengkap
                                          ? 'Selamat Datang Kembali'
                                          : 'Masuk ke Aplikasi',
                                      style: const TextStyle(
                                        fontSize: 19,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      _adaAkunOwnerLengkap
                                          ? 'Pilih metode masuk yang Anda inginkan.'
                                          : 'Masuk sebagai Owner dengan Google atau sebagai Karyawan dengan Kode Cabang.',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        height: 1.4,
                                        color: teksSekunder,
                                      ),
                                    ),
                                    const SizedBox(height: 22),

                                    if (_adaAkunOwnerLengkap) ...[
                                      ElevatedButton(
                                        onPressed: _sedangLoginGoogle
                                            ? null
                                            : _bukaLoginPin,
                                        style: ElevatedButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 14,
                                            horizontal: 16,
                                          ),
                                          minimumSize:
                                              const Size(double.infinity, 64),
                                        ),
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                Icon(
                                                  Icons.lock_open_rounded,
                                                  size: 20,
                                                ),
                                                SizedBox(width: 8),
                                                Text('Login dengan PIN (Owner)'),
                                              ],
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              _profilTersimpan!.email,
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w400,
                                                color: Colors.white
                                                    .withValues(alpha: 0.88),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      OutlinedButton.icon(
                                        onPressed: _sedangLoginGoogle
                                            ? null
                                            : _aksiLoginGoogle,
                                        icon: _sedangLoginGoogle
                                            ? const SizedBox(
                                                width: 18,
                                                height: 18,
                                                child:
                                                    CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                ),
                                              )
                                            : const Icon(
                                                Icons.g_mobiledata_rounded,
                                                size: 28,
                                              ),
                                        label: const Text(
                                          'Masuk dengan Google / Ganti Akun',
                                        ),
                                      ),
                                    ] else ...[
                                      ElevatedButton.icon(
                                        onPressed: _sedangLoginGoogle
                                            ? null
                                            : _aksiLoginGoogle,
                                        icon: _sedangLoginGoogle
                                            ? const SizedBox(
                                                width: 20,
                                                height: 20,
                                                child:
                                                    CircularProgressIndicator(
                                                  strokeWidth: 2.3,
                                                  color: Colors.white,
                                                ),
                                              )
                                            : const Icon(
                                                Icons.g_mobiledata_rounded,
                                                size: 30,
                                              ),
                                        label: const Text('Login dengan Google'),
                                      ),
                                    ],

                                    const SizedBox(height: 16),
                                    Row(
                                      children: [
                                        const Expanded(child: Divider()),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                          ),
                                          child: Text(
                                            'atau',
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              color: teksSekunder,
                                            ),
                                          ),
                                        ),
                                        const Expanded(child: Divider()),
                                      ],
                                    ),
                                    const SizedBox(height: 16),

                                    OutlinedButton.icon(
                                      onPressed: _sedangLoginGoogle
                                          ? null
                                          : _bukaLoginKodeStaff,
                                      icon: const Icon(Icons.badge_outlined),
                                      label: const Text(
                                        'Login dengan Kode (Karyawan)',
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    TextButton.icon(
                                      onPressed: _sedangLoginGoogle
                                          ? null
                                          : _bukaLayarPelanggan,
                                      icon: const Icon(
                                        Icons.tv_rounded,
                                        size: 18,
                                      ),
                                      label: const Text(
                                        'Mode Layar Pelanggan (Mirror 2 Device)',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}
