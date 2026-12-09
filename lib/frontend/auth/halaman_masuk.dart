import 'package:flutter/material.dart';

import '../../backend/data/database_lokal.dart';
import '../../backend/layanan/layanan_auth.dart';
import '../../backend/model/profil_owner.dart';
import '../../config/config_aplikasi.dart';
import '../../config/tema_aplikasi.dart';
import '../komponen/kartu_kontainer.dart';
import '../komponen/latar_pola_aplikasi.dart';
import '../komponen/notifikasi_popup.dart';
import '../owner/dashboard_owner.dart';
import 'halaman_buat_pin.dart';
import 'halaman_kode_staff.dart';
import 'halaman_layar_pelanggan.dart';
import 'halaman_pin.dart';

/// Halaman Masuk:
/// - Owner: Login dengan PIN (jika akun tersimpan) & Login dengan Google.
/// - Karyawan: Login dengan Kode Cabang.
/// - Pintasan Mode Layar Pelanggan di bagian bawah.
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
        NotifikasiPopup.tampilkan(
          context,
          hasil.pesan ?? 'Login Google gagal.',
          tipe: TipePopup.gagal,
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

  Widget _ikonGoogle({required bool gelap, required bool diTombolUtama}) {
    return Container(
      width: 26,
      height: 26,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(
          color: gelap ? TemaAplikasi.garisGelap : TemaAplikasi.garisTerang,
          width: 1.4,
        ),
      ),
      child: Image.asset(
        'assets/logo/google.png',
        fit: BoxFit.contain,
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
      body: LatarPolaAplikasi(
        anak: SafeArea(
        child: _sedangMuatAwal
            ? const Center(child: CircularProgressIndicator())
            : LayoutBuilder(
                builder: (context, batas) {
                  return SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 24,
                    ),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: (batas.maxHeight - 48).clamp(0, double.infinity),
                      ),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 420),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // Logo OPOS adaptif tema (tanpa background/hover, lebih besar)
                              Center(
                                child: Image.asset(
                                  ConfigAplikasi.logoUntukTema(temaGelap),
                                  height: 86,
                                  fit: BoxFit.contain,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                ConfigAplikasi.taglineAplikasi,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: teksSekunder,
                                ),
                              ),
                              const SizedBox(height: 24),

                              // Kartu Login Utama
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
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontSize: 19,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      _adaAkunOwnerLengkap
                                          ? 'Masuk cepat menggunakan PIN Owner atau akun Google Anda.'
                                          : 'Masuk sebagai Owner dengan Google atau sebagai Karyawan dengan Kode Cabang.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        height: 1.4,
                                        color: teksSekunder,
                                      ),
                                    ),
                                    const SizedBox(height: 20),

                                    if (_adaAkunOwnerLengkap) ...[
                                      ElevatedButton.icon(
                                        onPressed: _sedangLoginGoogle
                                            ? null
                                            : _bukaLoginPin,
                                        icon: const Icon(
                                          Icons.pin_outlined,
                                          size: 20,
                                        ),
                                        label: const Text('Login dengan PIN'),
                                      ),
                                      const SizedBox(height: 10),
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
                                            : _ikonGoogle(
                                                gelap: temaGelap,
                                                diTombolUtama: false,
                                              ),
                                        label: const Text(
                                          'Login dengan Google',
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
                                            : _ikonGoogle(
                                                gelap: temaGelap,
                                                diTombolUtama: true,
                                              ),
                                        label: const Text('Login dengan Google'),
                                      ),
                                    ],

                                    const SizedBox(height: 18),
                                    Row(
                                      children: [
                                        const Expanded(child: Divider()),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                          ),
                                          child: Text(
                                            'atau Karyawan',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: teksSekunder,
                                            ),
                                          ),
                                        ),
                                        const Expanded(child: Divider()),
                                      ],
                                    ),
                                    const SizedBox(height: 18),

                                    OutlinedButton.icon(
                                      onPressed: _sedangLoginGoogle
                                          ? null
                                          : _bukaLoginKodeStaff,
                                      icon: const Icon(
                                        Icons.badge_outlined,
                                        size: 20,
                                      ),
                                      label: const Text(
                                        'Login dengan Kode Cabang',
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              const SizedBox(height: 16),

                              // Pintasan Layar Pelanggan di luar kartu utama agar rapi
                              Center(
                                child: TextButton.icon(
                                  onPressed: _sedangLoginGoogle
                                      ? null
                                      : _bukaLayarPelanggan,
                                  icon: const Icon(
                                    Icons.tv_rounded,
                                    size: 18,
                                  ),
                                  label: const Text('Mode Layar Pelanggan'),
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
      ),
    );
  }
}
