import 'package:flutter/material.dart';

import '../../backend/data/database_lokal.dart';
import '../../backend/layanan/layanan_toko.dart';
import '../../backend/model/model_brand.dart';
import '../../backend/model/model_karyawan.dart';
import '../../config/config_aplikasi.dart';
import '../../config/tema_aplikasi.dart';
import '../komponen/kartu_kontainer.dart';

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
                    hintText: 'Dipakai juga untuk fitur darurat Minta Kode',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: ctrlPin,
                  keyboardType: TextInputType.number,
                  maxLength: ConfigAplikasi.panjangPinStaff,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: karyawanLama == null
                        ? 'PIN Pribadi (4 digit angka) *'
                        : 'Reset PIN Baru (kosongkan jika tidak diubah)',
                    counterText: '',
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
                  onPressed: () async {
                    if (ctrlNama.text.trim().isEmpty) {
                      setModal(() => errorLokal = 'Nama karyawan wajib diisi.');
                      return;
                    }
                    if (karyawanLama == null && ctrlPin.text.trim().length != 4) {
                      setModal(() => errorLokal = 'PIN wajib 4 digit angka.');
                      return;
                    }
                    final res = await LayananToko.instansi.simpanKaryawan(
                      karyawanLama: karyawanLama,
                      ownerId: widget.ownerId,
                      brandId: widget.brand.id,
                      cabangId: widget.cabang.id,
                      nama: ctrlNama.text,
                      email: ctrlEmail.text,
                      pinPolosBaru:
                          ctrlPin.text.trim().isEmpty ? null : ctrlPin.text.trim(),
                    );
                    if (!ctx.mounted) return;
                    if (!res.sukses) {
                      setModal(() => errorLokal = res.pesan);
                      return;
                    }
                    Navigator.pop(ctx);
                    _pesan(res.pesan);
                    await _muatData();
                  },
                  child: const Text('Simpan Karyawan'),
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

  void _pesan(String teks) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(teks), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    final slotAktifPenuh =
        _aktif.length >= ConfigAplikasi.batasSlotAktifStaff;

    return Scaffold(
      appBar: AppBar(title: Text('Kelola Karyawan • ${widget.cabang.nama}')),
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
                // Info Kode Cabang & Kuota
                KartuKontainer(
                  warnaLatar: TemaAplikasi.biruMuda.withValues(alpha: 0.45),
                  anak: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Kode Cabang: ${widget.cabang.kodeCabang}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: TemaAplikasi.biruTua,
                            ),
                          ),
                          const Text(
                            'Bagikan Kode Cabang + PIN pribadi ke karyawan.',
                            style: TextStyle(fontSize: 12),
                          ),
                        ],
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

                // Slot Cuti (maks 2/2)
                Text(
                  'Slot Cuti (${_cuti.length}/${ConfigAplikasi.batasSlotCutiStaff})',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                if (_cuti.isEmpty)
                  const KartuKontainer(
                    anak: Text(
                      'Tidak ada karyawan berstatus Cuti. PIN karyawan cuti otomatis dinonaktifkan sementara.',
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
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                Text(
                  k.email.isNotEmpty ? k.email : 'Tanpa email',
                  style: const TextStyle(fontSize: 12.5),
                ),
              ],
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
            child: Text(k.aktif ? 'Pindah Cuti' : 'Aktifkan'),
          ),
        ],
      ),
    );
  }
}
