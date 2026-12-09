import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../backend/data/database_lokal.dart';
import '../../backend/layanan/layanan_toko.dart';
import '../../backend/model/model_brand.dart';
import '../../config/config_aplikasi.dart';
import '../../config/tema_aplikasi.dart';
import '../komponen/dialog_pin_owner.dart';
import '../komponen/kartu_kontainer.dart';
import '../komponen/notifikasi_popup.dart';

/// Halaman Kelola Brand & Cabang (maks 3 Brand, maks 5 Cabang per Brand).
/// Mendukung mode offline (sync queue), generate ulang kode, logout paksa, & hapus berlapis ala GitHub.
class HalamanBrand extends StatefulWidget {
  const HalamanBrand({
    super.key,
    required this.ownerId,
    this.langsungBukaFormBaru = false,
  });

  final String ownerId;
  final bool langsungBukaFormBaru;

  @override
  State<HalamanBrand> createState() => _HalamanBrandState();
}

class _HalamanBrandState extends State<HalamanBrand> {
  static const List<String> _kategoriBawaan = [
    'Makanan & Minuman',
    'Kopi & Kafe',
    'Fashion',
    'Retail & Minimarket',
    'Jasa & Salon',
    'Elektronik',
    'Lainnya',
  ];

  List<Brand> _daftarBrand = [];
  Map<String, List<Cabang>> _cabangPerBrand = {};
  bool _memuat = true;

  @override
  void initState() {
    super.initState();
    _muatData().then((_) {
      if (widget.langsungBukaFormBaru && mounted) {
        _bukaFormBuatBrand();
      }
    });
  }

  Future<void> _muatData() async {
    setState(() => _memuat = true);
    final brands = await DatabaseLokal.instansi.ambilSemuaBrandAktif();
    final peta = <String, List<Cabang>>{};
    for (final b in brands) {
      peta[b.id] = await DatabaseLokal.instansi.ambilCabangAktif(brandId: b.id);
    }
    if (!mounted) return;
    setState(() {
      _daftarBrand = brands;
      _cabangPerBrand = peta;
      _memuat = false;
    });
  }

  Future<void> _bukaFormBuatBrand() async {
    if (_daftarBrand.length >= ConfigAplikasi.batasBrand) {
      _pesan('Maksimal 3 Brand per Owner sudah tercapai.');
      return;
    }

    final ctrlNamaBrand = TextEditingController();
    final ctrlNamaCabang = TextEditingController();
    final ctrlAlamat = TextEditingController();
    final ctrlTelepon = TextEditingController();
    String kategori = _kategoriBawaan.first;
    int langkah = 1;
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
                  langkah == 1
                      ? 'Langkah 1/2 — Buat Brand Baru'
                      : 'Langkah 2/2 — Buat Cabang Pertama',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 14),
                if (langkah == 1) ...[
                  TextField(
                    controller: ctrlNamaBrand,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Nama Brand *',
                      hintText: 'Contoh: Kopi Nusantara',
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: kategori,
                    decoration: const InputDecoration(
                      labelText: 'Kategori Usaha',
                    ),
                    items: _kategoriBawaan
                        .map((k) => DropdownMenuItem(value: k, child: Text(k)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setModal(() => kategori = v);
                    },
                  ),
                ] else ...[
                  TextField(
                    controller: ctrlNamaCabang,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText: 'Nama / Label Cabang 1 *',
                      hintText: '${ctrlNamaBrand.text.trim()} - Cabang 1 - Kota',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: ctrlAlamat,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Alamat Lengkap Cabang *',
                      hintText: 'Jl. Merdeka No. 10, Surabaya',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: ctrlTelepon,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'No. Telepon / WA Toko (Opsional)',
                      hintText: '0812xxxxxxxx',
                    ),
                  ),
                ],
                if (errorLokal != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    errorLokal!,
                    style: const TextStyle(
                      color: TemaAplikasi.merahBahaya,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                Row(
                  children: [
                    if (langkah == 2) ...[
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => setModal(() {
                            langkah = 1;
                            errorLokal = null;
                          }),
                          child: const Text('Kembali'),
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: ElevatedButton(
                        onPressed: sedangSimpan
                            ? null
                            : () async {
                                if (langkah == 1) {
                                  if (ctrlNamaBrand.text.trim().isEmpty) {
                                    setModal(
                                      () => errorLokal =
                                          'Nama Brand wajib diisi.',
                                    );
                                    return;
                                  }
                                  if (ctrlNamaCabang.text.trim().isEmpty) {
                                    ctrlNamaCabang.text =
                                        '${ctrlNamaBrand.text.trim()} - Cabang 1';
                                  }
                                  setModal(() {
                                    langkah = 2;
                                    errorLokal = null;
                                  });
                                  return;
                                }

                                if (ctrlNamaCabang.text.trim().isEmpty ||
                                    ctrlAlamat.text.trim().isEmpty) {
                                  setModal(
                                    () => errorLokal =
                                        'Nama Cabang dan Alamat wajib diisi.',
                                  );
                                  return;
                                }

                                setModal(() => sedangSimpan = true);
                                try {
                                  final res = await LayananToko.instansi
                                      .buatBrandDenganCabangPertama(
                                    ownerId: widget.ownerId,
                                    namaBrand: ctrlNamaBrand.text,
                                    kategoriBrand: kategori,
                                    namaCabang: ctrlNamaCabang.text,
                                    alamatCabang: ctrlAlamat.text,
                                    teleponCabang: ctrlTelepon.text,
                                  );
                                  if (!ctx.mounted) return;
                                  Navigator.pop(ctx);
                                  _pesan(res.pesan);
                                  await _muatData();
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
                            : Text(
                                langkah == 1
                                    ? 'Lanjut Isi Cabang 1'
                                    : 'Simpan Brand & Cabang',
                              ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _bukaFormTambahCabang(Brand brand) async {
    final cabangSekarang = _cabangPerBrand[brand.id] ?? [];
    if (cabangSekarang.length >= ConfigAplikasi.batasCabangPerBrand) {
      _pesan('Maksimal 5 Cabang per Brand sudah tercapai.');
      return;
    }

    final ctrlNama = TextEditingController(
      text: '${brand.nama} - Cabang ${cabangSekarang.length + 1}',
    );
    final ctrlAlamat = TextEditingController();
    final ctrlTelepon = TextEditingController();
    bool sedangSimpan = false;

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
                  'Tambah Cabang — ${brand.nama}',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: ctrlNama,
                  decoration: const InputDecoration(labelText: 'Nama Cabang *'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: ctrlAlamat,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Alamat Lengkap *',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: ctrlTelepon,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'No. Telepon / WA (Opsional)',
                  ),
                ),
                const SizedBox(height: 18),
                ElevatedButton(
                  onPressed: sedangSimpan
                      ? null
                      : () async {
                          if (ctrlNama.text.trim().isEmpty ||
                              ctrlAlamat.text.trim().isEmpty) {
                            return;
                          }
                          setModal(() => sedangSimpan = true);
                          try {
                            final res = await LayananToko.instansi.tambahCabang(
                              ownerId: widget.ownerId,
                              brandId: brand.id,
                              namaCabang: ctrlNama.text,
                              alamatCabang: ctrlAlamat.text,
                              teleponCabang: ctrlTelepon.text,
                            );
                            if (!ctx.mounted) return;
                            Navigator.pop(ctx);
                            _pesan(res.pesan);
                            await _muatData();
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
                      : const Text('Simpan Cabang'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _bukaEditBrand(Brand brand) async {
    final ctrlNama = TextEditingController(text: brand.nama);
    String kategori = _kategoriBawaan.contains(brand.kategori)
        ? brand.kategori
        : _kategoriBawaan.last;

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
                const Text(
                  'Edit Brand',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: ctrlNama,
                  decoration: const InputDecoration(labelText: 'Nama Brand'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: kategori,
                  decoration: const InputDecoration(labelText: 'Kategori'),
                  items: _kategoriBawaan
                      .map((k) => DropdownMenuItem(value: k, child: Text(k)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setModal(() => kategori = v);
                  },
                ),
                const SizedBox(height: 18),
                ElevatedButton(
                  onPressed: () async {
                    if (ctrlNama.text.trim().isEmpty) return;
                    final res = await LayananToko.instansi.ubahBrand(
                      brand: brand,
                      namaBaru: ctrlNama.text,
                      kategoriBaru: kategori,
                    );
                    if (!ctx.mounted) return;
                    Navigator.pop(ctx);
                    _pesan(res.pesan);
                    await _muatData();
                  },
                  child: const Text('Simpan Perubahan'),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    Navigator.pop(ctx);
                    await _alurHapusBerlapis(
                      apakahBrand: true,
                      namaTarget: brand.nama,
                      detailTambahan:
                          'Menghapus Brand akan menghapus seluruh cabang, produk, karyawan, kode cabang, dan PIN terkait.',
                      brand: brand,
                    );
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: TemaAplikasi.merahBahaya,
                    side: const BorderSide(color: TemaAplikasi.merahBahaya),
                  ),
                  icon: const Icon(Icons.delete_forever_outlined),
                  label: const Text('Hapus Brand'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _bukaDetailCabang(Brand brand, Cabang cabang) async {
    final ctrlNama = TextEditingController(text: cabang.nama);
    final ctrlAlamat = TextEditingController(text: cabang.alamat);
    final ctrlTelepon = TextEditingController(text: cabang.telepon);
    String status = cabang.status == 'tutup' ? 'tutup' : 'aktif';
    Cabang cabangAktif = cabang;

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
                  'Detail & Edit Cabang',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  brand.nama,
                  style: const TextStyle(
                    color: TemaAplikasi.biruUtama,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 14),

                // Kartu Kode Cabang 6 Karakter
                KartuKontainer(
                  warnaLatar: TemaAplikasi.biruMuda.withValues(alpha: 0.45),
                  anak: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Kode Cabang (Login Karyawan & Layar Pelanggan)',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Text(
                            cabangAktif.kodeCabang,
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 4,
                              color: TemaAplikasi.biruTua,
                            ),
                          ),
                          const Spacer(),
                          IconButton(
                            tooltip: 'Salin Kode',
                            onPressed: () {
                              Clipboard.setData(
                                ClipboardData(text: cabangAktif.kodeCabang),
                              );
                              _pesan(
                                'Kode "${cabangAktif.kodeCabang}" disalin.',
                              );
                            },
                            icon: const Icon(Icons.copy_rounded),
                          ),
                          TextButton(
                            onPressed: () async {
                              final res = await LayananToko.instansi
                                  .generateUlangKodeCabang(cabangAktif);
                              if (res.data is Cabang) {
                                setModal(() => cabangAktif = res.data as Cabang);
                              }
                              _pesan(res.pesan);
                              _muatData();
                            },
                            child: const Text('Generate Ulang'),
                          ),
                        ],
                      ),
                      if (!cabangAktif.sudahTersinkron)
                        const Text(
                          'Belum tersinkron (butuh internet agar bisa dipakai Staff)',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: TemaAplikasi.oranyePeringatan,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Info Perangkat Aktif + Logout Paksa
                KartuKontainer(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  anak: Row(
                    children: [
                      const Icon(Icons.devices_outlined),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Perangkat Aktif: ${cabangAktif.jumlahPerangkatAktif} HP',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      TextButton(
                        onPressed: () async {
                          final res = await LayananToko.instansi
                              .logoutPaksaPerangkatCabang(cabangAktif);
                          _pesan(res.pesan);
                          await _muatData();
                        },
                        style: TextButton.styleFrom(
                          foregroundColor: TemaAplikasi.merahBahaya,
                        ),
                        child: const Text('Logout Paksa'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                TextField(
                  controller: ctrlNama,
                  decoration: const InputDecoration(labelText: 'Nama Cabang'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: ctrlAlamat,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Alamat Lengkap'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: ctrlTelepon,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'No. Telepon / WA Toko (untuk Struk)',
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: status,
                  decoration: const InputDecoration(labelText: 'Status Cabang'),
                  items: const [
                    DropdownMenuItem(value: 'aktif', child: Text('Aktif')),
                    DropdownMenuItem(
                      value: 'tutup',
                      child: Text('Tutup Sementara'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setModal(() => status = v);
                  },
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () async {
                    if (ctrlNama.text.trim().isEmpty ||
                        ctrlAlamat.text.trim().isEmpty) {
                      return;
                    }
                    final res = await LayananToko.instansi.ubahCabang(
                      cabang: cabangAktif,
                      namaBaru: ctrlNama.text,
                      alamatBaru: ctrlAlamat.text,
                      teleponBaru: ctrlTelepon.text,
                      statusBaru: status,
                    );
                    if (!ctx.mounted) return;
                    Navigator.pop(ctx);
                    _pesan(res.pesan);
                    await _muatData();
                  },
                  child: const Text('Simpan Perubahan Cabang'),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    Navigator.pop(ctx);
                    await _alurHapusBerlapis(
                      apakahBrand: false,
                      namaTarget: cabangAktif.nama,
                      detailTambahan:
                          'Brand: ${brand.nama}\nAlamat: ${cabangAktif.alamat}',
                      cabang: cabangAktif,
                    );
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: TemaAplikasi.merahBahaya,
                    side: const BorderSide(color: TemaAplikasi.merahBahaya),
                  ),
                  icon: const Icon(Icons.delete_outline_rounded),
                  label: const Text('Hapus Cabang'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Alur Konfirmasi Hapus Berlapis ala GitHub (sesuai docs/ALUR_APLIKASI.md 6.A):
  /// 1. Larangan hapus cabang terakhir + cek perangkat aktif (online/offline).
  /// 2. Dialog konfirmasi awal.
  /// 3. Card Warning + ketik persis Nama Brand / Cabang.
  /// 4. Verifikasi PIN Owner 6 digit (dengan progressive cooldown).
  Future<void> _alurHapusBerlapis({
    required bool apakahBrand,
    required String namaTarget,
    required String detailTambahan,
    Brand? brand,
    Cabang? cabang,
  }) async {
    if (!apakahBrand && cabang != null) {
      final sisaBrand = _cabangPerBrand[cabang.brandId] ?? [];
      if (sisaBrand.length <= 1) {
        _pesan(
          'Cabang terakhir tidak dapat dihapus. Hapus Brand-nya melalui Edit Brand jika ingin menghapus seluruhnya.',
        );
        return;
      }
    }

    final cekAktif = await LayananToko.instansi.cekStatusAktifOnline(
      brandId: brand?.id,
      cabangId: cabang?.id,
    );
    if (!mounted) return;

    // 1. Dialog Konfirmasi Awal
    final yakinAwal = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(apakahBrand ? 'Hapus Brand?' : 'Hapus Cabang?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Anda yakin ingin menghapus "$namaTarget"?'),
            if (cekAktif.info.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: TemaAplikasi.oranyePeringatan.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  cekAktif.info,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: TemaAplikasi.merahBahaya,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              cekAktif.jumlahPerangkatAktif > 0
                  ? 'Paksa Hapus & Logout Semua'
                  : 'Yakin, Lanjutkan',
            ),
          ),
        ],
      ),
    );
    if (yakinAwal != true || !mounted) return;

    // 2. Card Warning + Ketik Nama Target secara persis
    final ctrlKetik = TextEditingController();
    final cocokKetik = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) {
          final valid = ctrlKetik.text.trim() == namaTarget.trim();
          return AlertDialog(
            title: const Text('Peringatan Penghapusan Permanen'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: TemaAplikasi.merahBahaya.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: TemaAplikasi.merahBahaya.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          detailTambahan,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          '• Pastikan seluruh perangkat kasir sudah logout.\n'
                          '• Pastikan tidak ada transaksi/pembayaran berjalan.\n'
                          '• Pastikan data offline sudah tersinkron.',
                          style: TextStyle(fontSize: 12.5, height: 1.4),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Ketik "$namaTarget" untuk melanjutkan:',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: ctrlKetik,
                    onChanged: (_) => setModal(() {}),
                    decoration: InputDecoration(hintText: namaTarget),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Batal'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: TemaAplikasi.merahBahaya,
                ),
                onPressed: valid ? () => Navigator.pop(ctx, true) : null,
                child: const Text('Lanjut Verifikasi PIN'),
              ),
            ],
          );
        },
      ),
    );
    if (cocokKetik != true || !mounted) return;

    // 3. Verifikasi PIN Owner 6 Digit
    final pinValid = await tampilkanDialogPinOwner(
      context,
      judul: apakahBrand ? 'Konfirmasi Hapus Brand' : 'Konfirmasi Hapus Cabang',
      deskripsi:
          'Masukkan PIN Owner ${ConfigAplikasi.panjangPinOwner} digit untuk menghapus "$namaTarget".',
    );
    if (!pinValid || !mounted) return;

    final hasil = apakahBrand && brand != null
        ? await LayananToko.instansi.hapusBrand(brand)
        : await LayananToko.instansi.hapusCabang(cabang!);

    if (!mounted) return;
    _pesan(hasil.pesan);
    await _muatData();
  }

  void _pesan(String teks) {
    NotifikasiPopup.tampilkan(context, teks);
  }

  @override
  Widget build(BuildContext context) {
    final penuhBrand = _daftarBrand.length >= ConfigAplikasi.batasBrand;

    return Scaffold(
      appBar: AppBar(title: const Text('Kelola Brand & Cabang')),
      body: _memuat
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (_daftarBrand.isEmpty)
                  KartuKontainer(
                    padding: const EdgeInsets.all(22),
                    anak: Column(
                      children: [
                        const Text(
                          'Belum ada Brand terdaftar.',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Buat Brand pertama beserta Cabang 1 untuk mulai menggunakan semua fitur POS App.',
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  )
                else
                  for (final brand in _daftarBrand) ...[
                    _kartuBrand(brand),
                    const SizedBox(height: 14),
                  ],

                const SizedBox(height: 8),
                ElevatedButton.icon(
                  onPressed: penuhBrand ? null : _bukaFormBuatBrand,
                  icon: const Icon(Icons.add_business_rounded),
                  label: Text(
                    penuhBrand
                        ? 'Kuota Brand Penuh (${_daftarBrand.length}/${ConfigAplikasi.batasBrand})'
                        : '+ Tambah Brand (${_daftarBrand.length}/${ConfigAplikasi.batasBrand})',
                  ),
                ),
              ],
            ),
    );
  }

  Widget _kartuBrand(Brand brand) {
    final cabangs = _cabangPerBrand[brand.id] ?? [];
    final penuhCabang = cabangs.length >= ConfigAplikasi.batasCabangPerBrand;

    return KartuKontainer(
      anak: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      brand.nama,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${brand.kategori} • ${cabangs.length}/${ConfigAplikasi.batasCabangPerBrand} Cabang',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: TemaAplikasi.biruUtama,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              OutlinedButton(
                onPressed: () => _bukaEditBrand(brand),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                child: const Text('Edit Brand'),
              ),
            ],
          ),
          const Divider(height: 22),
          for (final c in cabangs) ...[
            InkWell(
              onTap: () => _bukaDetailCabang(brand, c),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: TemaAplikasi.biruMuda.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: TemaAplikasi.garisTerang),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  c.nama,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14.5,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: c.aktifOperasional
                                      ? TemaAplikasi.hijauSukses
                                          .withValues(alpha: 0.14)
                                      : TemaAplikasi.oranyePeringatan
                                          .withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  c.aktifOperasional ? 'Aktif' : 'Tutup',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: c.aktifOperasional
                                        ? TemaAplikasi.hijauSukses
                                        : TemaAplikasi.oranyePeringatan,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            c.alamat,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12.5),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Kode: ${c.kodeCabang}${c.sudahTersinkron ? "" : " • Belum tersinkron"}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: TemaAplikasi.biruTua,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded),
                  ],
                ),
              ),
            ),
          ],
          if (!penuhCabang)
            OutlinedButton.icon(
              onPressed: () => _bukaFormTambahCabang(brand),
              icon: const Icon(Icons.add_rounded, size: 20),
              label: const Text('+ Tambah Cabang'),
            ),
        ],
      ),
    );
  }
}
