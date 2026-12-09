import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../backend/data/database_lokal.dart';
import '../../backend/layanan/layanan_toko.dart';
import '../../backend/model/model_brand.dart';
import '../../backend/model/model_karyawan.dart';
import '../../config/config_aplikasi.dart';
import '../../config/tema_aplikasi.dart';
import '../komponen/banner_konteks_toko.dart';
import '../komponen/kartu_kontainer.dart';
import '../komponen/notifikasi_popup.dart';

/// Halaman Kelola Karyawan mengikuti Cabang aktif di Header Layer 2.
/// Kuota per cabang: 3 Slot Aktif (maks 3/3) dan 2 Slot Cuti (maks 2/2).
class HalamanKaryawan extends StatefulWidget {
  const HalamanKaryawan({
    super.key,
    required this.ownerId,
    required this.brand,
    required this.cabang,
  });

  final String ownerId;
  final Brand brand;
  final Cabang cabang;

  @override
  State<HalamanKaryawan> createState() => _HalamanKaryawanState();
}

class _HalamanKaryawanState extends State<HalamanKaryawan> {
  static const MethodChannel _kanalEmail = MethodChannel('pos_app/email');
  List<Karyawan> _daftar = [];
  bool _memuat = true;

  List<Karyawan> get _aktif => _daftar.where((k) => k.aktif).toList();
  List<Karyawan> get _cuti => _daftar.where((k) => k.cuti).toList();

  @override
  void initState() {
    super.initState();
    _muatData();
  }

  Future<void> _muatData() async {
    setState(() => _memuat = true);
    final list =
        await DatabaseLokal.instansi.ambilKaryawanCabang(widget.cabang.id);
    if (!mounted) return;
    setState(() {
      _daftar = list;
      _memuat = false;
    });
  }

  Future<void> _bukaFormKaryawan({Karyawan? karyawanLama}) async {
    final ctrlNama = TextEditingController(text: karyawanLama?.nama ?? '');
    final ctrlEmail = TextEditingController(text: karyawanLama?.email ?? '');
    final ctrlPin = TextEditingController();
    bool sembunyikanPin = true;
    bool sedangSimpan = false;
    String? errorLokal;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              20,
              4,
              20,
              MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  karyawanLama == null
                      ? 'Tambah Karyawan Baru'
                      : 'Edit / Reset PIN Karyawan',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: ctrlNama,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Nama Karyawan *',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: ctrlEmail,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email Karyawan (Opsional)',
                    hintText: 'Kirim Kode Cabang & PIN ke email ini',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: ctrlPin,
                  keyboardType: TextInputType.number,
                  maxLength: ConfigAplikasi.panjangPinStaff,
                  obscureText: sembunyikanPin,
                  decoration: InputDecoration(
                    labelText: karyawanLama == null
                        ? 'PIN Pribadi (4 digit angka) *'
                        : 'Reset PIN Baru (kosongkan jika tidak diubah)',
                    counterText: '',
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
                if (errorLokal != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    errorLokal!,
                    style: const TextStyle(
                      color: TemaAplikasi.merahBahaya,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: sedangSimpan
                      ? null
                      : () async {
                          if (ctrlNama.text.trim().isEmpty) {
                            setModal(
                              () => errorLokal = 'Nama karyawan wajib diisi.',
                            );
                            return;
                          }
                          if (karyawanLama == null &&
                              ctrlPin.text.trim().length != 4) {
                            setModal(
                              () => errorLokal = 'PIN wajib 4 digit angka.',
                            );
                            return;
                          }
                          setModal(() => sedangSimpan = true);
                          try {
                            final emailBersih = ctrlEmail.text.trim();
                            final pinBaru = ctrlPin.text.trim();
                            final res =
                                await LayananToko.instansi.simpanKaryawan(
                              karyawanLama: karyawanLama,
                              ownerId: widget.ownerId,
                              brandId: widget.brand.id,
                              cabangId: widget.cabang.id,
                              nama: ctrlNama.text,
                              email: emailBersih,
                              pinPolosBaru: pinBaru.isEmpty ? null : pinBaru,
                            );
                            if (!ctx.mounted) return;
                            if (!res.sukses) {
                              setModal(() {
                                sedangSimpan = false;
                                errorLokal = res.pesan;
                              });
                              return;
                            }
                            Navigator.pop(ctx);
                            _pesan(res.pesan);
                            await _muatData();

                            // Jika email karyawan diisi, tawarkan langsung kirim Kode Cabang & PIN ke emailnya.
                            if (mounted && emailBersih.isNotEmpty) {
                              await _tawarkanKirimEmail(
                                email: emailBersih,
                                namaKaryawan: ctrlNama.text.trim(),
                                pinPolos: pinBaru.isEmpty ? null : pinBaru,
                              );
                            }
                          } catch (_) {
                            if (ctx.mounted) {
                              setModal(() => sedangSimpan = false);
                            }
                          }
                        },
                  child: sedangSimpan
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Simpan Karyawan'),
                ),
                if (karyawanLama != null) ...[
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final res = await LayananToko.instansi
                          .hapusKaryawan(karyawanLama);
                      if (!ctx.mounted) return;
                      Navigator.pop(ctx);
                      _pesan(res.pesan);
                      await _muatData();
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: TemaAplikasi.merahBahaya,
                      side: const BorderSide(color: TemaAplikasi.merahBahaya),
                    ),
                    icon: const Icon(Icons.delete_outline_rounded),
                    label: const Text('Hapus Karyawan'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _tawarkanKirimEmail({
    required String email,
    required String namaKaryawan,
    String? pinPolos,
  }) async {
    final kirim = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Kirim Akses ke Email?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Kirim informasi login kasir ke email $email?',
              style: const TextStyle(fontSize: 14),
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: TemaAplikasi.biruMuda,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Kode Cabang: ${widget.cabang.kodeCabang}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: TemaAplikasi.biruTua,
                    ),
                  ),
                  if (pinPolos != null && pinPolos.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      'PIN Kasir: $pinPolos',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: TemaAplikasi.biruTua,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Nanti Saja'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(ctx, true),
            icon: const Icon(Icons.send_rounded, size: 18),
            label: const Text('Kirim Email'),
          ),
        ],
      ),
    );

    if (kirim == true && mounted) {
      await _kirimEmailAksesKaryawan(
        email: email,
        namaKaryawan: namaKaryawan,
        pinPolos: pinPolos,
      );
    }
  }

  Future<void> _kirimEmailAksesKaryawan({
    required String email,
    required String namaKaryawan,
    String? pinPolos,
  }) async {
    final subjek =
        'Akses Kasir ${ConfigAplikasi.namaAplikasi} - ${widget.brand.nama} (${widget.cabang.nama})';
    final buffer = StringBuffer()
      ..writeln('Halo $namaKaryawan,')
      ..writeln()
      ..writeln(
        'Berikut data akses login kasir Anda untuk ${widget.brand.nama} - ${widget.cabang.nama}:',
      )
      ..writeln()
      ..writeln('Kode Cabang : ${widget.cabang.kodeCabang}');
    if (pinPolos != null && pinPolos.isNotEmpty) {
      buffer.writeln('PIN Kasir   : $pinPolos');
    }
    buffer
      ..writeln()
      ..writeln('Cara masuk:')
      ..writeln('1. Buka aplikasi ${ConfigAplikasi.namaAplikasi}.')
      ..writeln('2. Pilih "Login dengan Kode Cabang" lalu masukkan Kode Cabang di atas.')
      ..writeln('3. Geser "Buka Kasir" lalu masukkan 4 digit PIN Kasir Anda.')
      ..writeln()
      ..writeln('Harap jaga kerahasiaan PIN Anda.');

    final isi = buffer.toString();

    bool berhasilBukaEmail = false;
    try {
      final res = await _kanalEmail.invokeMethod<bool>('kirimEmail', {
        'tujuan': email,
        'subjek': subjek,
        'isi': isi,
      });
      berhasilBukaEmail = res == true;
    } catch (_) {
      berhasilBukaEmail = false;
    }

    if (!berhasilBukaEmail) {
      await SharePlus.instance.share(
        ShareParams(
          subject: subjek,
          text: 'Kepada: $email\n\n$isi',
        ),
      );
    }
  }

  void _pesan(String teks) {
    NotifikasiPopup.tampilkan(context, teks);
  }

  @override
  Widget build(BuildContext context) {
    final slotAktifPenuh =
        _aktif.length >= ConfigAplikasi.batasSlotAktifStaff;

    return Scaffold(
      appBar: AppBar(title: const Text('Kelola Karyawan')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: slotAktifPenuh ? null : () => _bukaFormKaryawan(),
        backgroundColor:
            slotAktifPenuh ? Colors.grey : TemaAplikasi.biruUtama,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: Text(slotAktifPenuh ? 'Slot Aktif Penuh (3/3)' : 'Tambah Staff'),
      ),
      body: _memuat
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              children: [
                BannerKonteksToko(
                  namaBrand: widget.brand.nama,
                  namaCabang: widget.cabang.nama,
                ),
                // Info Kode Cabang & Kuota
                KartuKontainer(
                  warnaLatar: Theme.of(context).brightness == Brightness.dark
                      ? const Color(0xFF162235)
                      : TemaAplikasi.biruMuda.withValues(alpha: 0.65),
                  anak: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Kode Cabang: ${widget.cabang.kodeCabang}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: TemaAplikasi.biruUtama,
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'Bagikan Kode Cabang + PIN 4 digit pribadi ke karyawan.',
                        style: TextStyle(fontSize: 12.5),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Slot Aktif (maks 3/3)
                Text(
                  'Karyawan Aktif (${_aktif.length}/${ConfigAplikasi.batasSlotAktifStaff})',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                if (_aktif.isEmpty)
                  const KartuKontainer(
                    anak: Text('Belum ada karyawan aktif di cabang ini.'),
                  )
                else
                  for (final k in _aktif) ...[
                    _kartuKaryawan(k),
                    const SizedBox(height: 8),
                  ],

                const SizedBox(height: 16),

                // Karyawan Nonaktif (maks 2/2)
                Text(
                  'Karyawan Nonaktif (${_cuti.length}/${ConfigAplikasi.batasSlotCutiStaff})',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                if (_cuti.isEmpty)
                  const KartuKontainer(
                    anak: Text(
                      'Tidak ada karyawan nonaktif. PIN karyawan nonaktif otomatis dinonaktifkan sementara.',
                    ),
                  )
                else
                  for (final k in _cuti) ...[
                    _kartuKaryawan(k),
                    const SizedBox(height: 8),
                  ],
              ],
            ),
    );
  }

  Widget _kartuKaryawan(Karyawan k) {
    return KartuKontainer(
      padding: const EdgeInsets.all(14),
      saatDitekan: () => _bukaFormKaryawan(karyawanLama: k),
      anak: Row(
        children: [
          CircleAvatar(
            backgroundColor: k.aktif
                ? TemaAplikasi.biruMuda
                : Colors.grey.withValues(alpha: 0.2),
            child: Text(
              k.nama.isNotEmpty ? k.nama[0].toUpperCase() : 'K',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: k.aktif ? TemaAplikasi.biruUtama : Colors.grey,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  k.nama,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                Text(
                  k.email.isNotEmpty ? k.email : 'Tanpa email',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12.5),
                ),
              ],
            ),
          ),
          if (k.email.isNotEmpty)
            IconButton(
              onPressed: () => _kirimEmailAksesKaryawan(
                email: k.email,
                namaKaryawan: k.nama,
              ),
              tooltip: 'Kirim Kode Cabang ke Email',
              icon: const Icon(
                Icons.mail_outline_rounded,
                color: TemaAplikasi.biruUtama,
                size: 21,
              ),
            ),
          OutlinedButton(
            onPressed: () async {
              final target = k.aktif ? 'cuti' : 'aktif';
              final res =
                  await LayananToko.instansi.ubahStatusKaryawan(k, target);
              _pesan(res.pesan);
              await _muatData();
            },
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 36),
              padding: const EdgeInsets.symmetric(horizontal: 10),
            ),
            child: Text(k.aktif ? 'Nonaktifkan' : 'Aktifkan'),
          ),
        ],
      ),
    );
  }
}
