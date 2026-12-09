import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../backend/data/database_lokal.dart';
import '../../backend/layanan/layanan_auth.dart';
import '../../config/config_aplikasi.dart';
import '../../config/tema_aplikasi.dart';
import '../komponen/kartu_kontainer.dart';
import '../komponen/notifikasi_popup.dart';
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
  void initState() {
    super.initState();
    _muatKodeTerakhir();
  }

  Future<void> _muatKodeTerakhir() async {
    final kodeTerakhir =
        await DatabaseLokal.instansi.ambilNilaiSesi('kode_cabang_terakhir');
    if (!mounted) return;
    if (kodeTerakhir != null && kodeTerakhir.trim().isNotEmpty) {
      final bersih = kodeTerakhir.trim().toUpperCase();
      setState(() {
        _ctrlKode.text = bersih;
        _ctrlKode.selection = TextSelection.fromPosition(
          TextPosition(offset: bersih.length),
        );
      });
    }
  }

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
  /// Staff wajib mengisi Nama Karyawan dan 4 digit PIN miliknya agar diverifikasi
  /// terlebih dahulu sebelum notifikasi permintaan kode dikirim ke Owner.
  Future<void> _aksiMintaKode() async {
    if (_sedangMintaKode) return;

    final ctrlNama = TextEditingController();
    final ctrlPin = TextEditingController();
    bool sembunyikanPin = true;
    String? errorDialog;

    final dataInput = await showModalBottomSheet<({String nama, String pin})>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              22,
              4,
              22,
              MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Minta Kode Cabang ke Owner',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Masukkan Nama Karyawan dan 4 digit PIN Anda yang terdaftar agar Owner mengetahui siapa yang meminta kode cabang.',
                  style: TextStyle(fontSize: 13, height: 1.4),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: ctrlNama,
                  textCapitalization: TextCapitalization.words,
                  autofocus: true,
                  onChanged: (_) {
                    if (errorDialog != null) {
                      setModal(() => errorDialog = null);
                    }
                  },
                  decoration: const InputDecoration(
                    labelText: 'Nama Karyawan *',
                    hintText: 'Sesuai nama yang didaftarkan Owner',
                    prefixIcon: Icon(Icons.person_outline_rounded),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: ctrlPin,
                  keyboardType: TextInputType.number,
                  maxLength: ConfigAplikasi.panjangPinStaff,
                  obscureText: sembunyikanPin,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (_) {
                    if (errorDialog != null) {
                      setModal(() => errorDialog = null);
                    }
                  },
                  decoration: InputDecoration(
                    labelText: 'PIN Karyawan (4 digit) *',
                    counterText: '',
                    prefixIcon: const Icon(Icons.pin_outlined),
                    suffixIcon: IconButton(
                      onPressed: () =>
                          setModal(() => sembunyikanPin = !sembunyikanPin),
                      icon: Icon(
                        sembunyikanPin
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),
                  ),
                ),
                if (errorDialog != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: TemaAplikasi.merahBahaya.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      errorDialog!,
                      style: const TextStyle(
                        color: TemaAplikasi.merahBahaya,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                ElevatedButton.icon(
                  onPressed: () {
                    final nama = ctrlNama.text.trim();
                    final pin = ctrlPin.text.trim();
                    if (nama.isEmpty) {
                      setModal(
                        () => errorDialog = 'Nama karyawan wajib diisi.',
                      );
                      return;
                    }
                    if (pin.length != ConfigAplikasi.panjangPinStaff) {
                      setModal(
                        () => errorDialog = 'PIN karyawan wajib 4 digit angka.',
                      );
                      return;
                    }
                    Navigator.pop(ctx, (nama: nama, pin: pin));
                  },
                  icon: const Icon(Icons.send_rounded, size: 18),
                  label: const Text('Verifikasi & Kirim Permintaan'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (dataInput == null || !mounted) return;

    setState(() => _sedangMintaKode = true);
    final res = await LayananAuth.instansi.mintaKodeKeOwner(
      namaKaryawan: dataInput.nama,
      pinKaryawan: dataInput.pin,
    );
    if (!mounted) return;
    setState(() => _sedangMintaKode = false);
    _pesan(res.pesan ?? 'Permintaan diproses.');
  }

  void _pesan(String teks) {
    NotifikasiPopup.tampilkan(context, teks);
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
                      onChanged: (_) => setState(() {}),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9]')),
                      ],
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 6,
                      ),
                      decoration: InputDecoration(
                        hintText: 'A1B2C3',
                        counterText: '',
                        suffixIcon: _ctrlKode.text.isNotEmpty
                            ? IconButton(
                                onPressed: () {
                                  _ctrlKode.clear();
                                  setState(() {});
                                },
                                tooltip: 'Hapus Kode',
                                icon: const Icon(Icons.close_rounded),
                              )
                            : null,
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
