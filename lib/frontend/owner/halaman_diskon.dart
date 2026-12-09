import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../backend/data/database_lokal.dart';
import '../../backend/layanan/layanan_toko.dart';
import '../../backend/layanan/util_keamanan.dart';
import '../../backend/model/model_brand.dart';
import '../../backend/model/model_diskon.dart';
import '../../config/tema_aplikasi.dart';
import '../komponen/banner_konteks_toko.dart';
import '../komponen/kartu_kontainer.dart';
import '../komponen/notifikasi_popup.dart';

/// Halaman Kelola Diskon / Promo milik Brand aktif.
/// Kasir hanya bisa memilih diskon aktif yang dibuat Owner di halaman ini.
class HalamanDiskon extends StatefulWidget {
  const HalamanDiskon({
    super.key,
    required this.ownerId,
    required this.brand,
    required this.cabangAktif,
  });

  final String ownerId;
  final Brand brand;
  final Cabang cabangAktif;

  @override
  State<HalamanDiskon> createState() => _HalamanDiskonState();
}

class _HalamanDiskonState extends State<HalamanDiskon> {
  List<Diskon> _daftar = [];
  List<Cabang> _cabangs = [];
  bool _memuat = true;

  @override
  void initState() {
    super.initState();
    _muatData();
  }

  Future<void> _muatData() async {
    setState(() => _memuat = true);
    final list = await DatabaseLokal.instansi.ambilDiskonBrand(widget.brand.id);
    final cabangs =
        await DatabaseLokal.instansi.ambilCabangAktif(brandId: widget.brand.id);
    if (!mounted) return;
    setState(() {
      _daftar = list;
      _cabangs = cabangs;
      _memuat = false;
    });
  }

  Future<void> _bukaFormDiskon({Diskon? diskonLama}) async {
    final ctrlNama = TextEditingController(text: diskonLama?.nama ?? '');
    String tipe = diskonLama?.tipe ?? 'persen';
    final ctrlNilai = TextEditingController(
      text: diskonLama != null
          ? (diskonLama.apakahPersen
              ? diskonLama.nilai.toString()
              : UtilKeamanan.formatRibuan(diskonLama.nilai))
          : '',
    );
    final ctrlMaksPotongan = TextEditingController(
      text: diskonLama != null && diskonLama.maksimalPotongan > 0
          ? UtilKeamanan.formatRibuan(diskonLama.maksimalPotongan)
          : '',
    );
    final ctrlMin = TextEditingController(
      text: diskonLama != null && diskonLama.minimalBelanja > 0
          ? UtilKeamanan.formatRibuan(diskonLama.minimalBelanja)
          : '',
    );
    bool aktif = diskonLama?.aktif ?? true;
    bool sedangSimpan = false;
    final cabangDipilih = Set<String>.from(
      diskonLama != null && diskonLama.cabangIds.isNotEmpty
          ? diskonLama.cabangIds
          : [widget.cabangAktif.id],
    );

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
                  diskonLama == null ? 'Buat Diskon Baru' : 'Edit Diskon',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: ctrlNama,
                  decoration: const InputDecoration(
                    labelText: 'Nama Promo / Diskon *',
                    hintText: 'Contoh: Diskon Opening 10%',
                  ),
                ),
                const SizedBox(height: 12),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'persen', label: Text('Persen (%)')),
                    ButtonSegment(value: 'nominal', label: Text('Nominal (Rp)')),
                  ],
                  selected: {tipe},
                  onSelectionChanged: (s) {
                    setModal(() {
                      tipe = s.first;
                      ctrlNilai.clear();
                    });
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: ctrlNilai,
                  keyboardType: TextInputType.number,
                  inputFormatters: tipe == 'nominal'
                      ? [FormatterRupiah()]
                      : [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(
                    labelText: tipe == 'persen'
                        ? 'Persentase Diskon (1 - 100) *'
                        : 'Nominal Potongan (Rp) *',
                    hintText: tipe == 'persen' ? 'Misal: 50' : 'Misal: 15.000',
                    prefixText: tipe == 'nominal' ? 'Rp ' : null,
                    suffixText: tipe == 'persen' ? '%' : null,
                  ),
                ),
                if (tipe == 'persen') ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: ctrlMaksPotongan,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FormatterRupiah()],
                    decoration: const InputDecoration(
                      labelText: 'Maksimal Potongan (Opsional)',
                      hintText: 'Misal: 20.000 (kosongkan jika tanpa batas)',
                      prefixText: 'Rp ',
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: ctrlMin,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FormatterRupiah()],
                  decoration: const InputDecoration(
                    labelText: 'Minimal Belanja (Opsional)',
                    hintText: 'Misal: 50.000',
                    prefixText: 'Rp ',
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Status Promo Aktif'),
                  value: aktif,
                  onChanged: (v) => setModal(() => aktif = v),
                ),
                const Text(
                  'Berlaku di Cabang:',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                for (final c in _cabangs)
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(c.nama),
                    value: cabangDipilih.contains(c.id),
                    onChanged: (v) {
                      setModal(() {
                        if (v == true) {
                          cabangDipilih.add(c.id);
                        } else if (cabangDipilih.length > 1) {
                          cabangDipilih.remove(c.id);
                        }
                      });
                    },
                  ),
                const SizedBox(height: 14),
                ElevatedButton(
                  onPressed: sedangSimpan
                      ? null
                      : () async {
                          final nama = ctrlNama.text.trim();
                          final nilai = UtilKeamanan.parseRupiah(ctrlNilai.text);
                          final minBelanja =
                              UtilKeamanan.parseRupiah(ctrlMin.text);
                          final maksPotongan = tipe == 'persen'
                              ? UtilKeamanan.parseRupiah(ctrlMaksPotongan.text)
                              : 0;
                          if (nama.isEmpty || nilai <= 0) return;

                          setModal(() => sedangSimpan = true);
                          try {
                            final sekarang = DateTime.now().toIso8601String();
                            final diskon = diskonLama == null
                                ? Diskon(
                                    id: UtilKeamanan.buatUuid(),
                                    brandId: widget.brand.id,
                                    ownerId: widget.ownerId,
                                    nama: nama,
                                    tipe: tipe,
                                    nilai: tipe == 'persen'
                                        ? nilai.clamp(1, 100)
                                        : nilai,
                                    minimalBelanja: minBelanja,
                                    maksimalPotongan: maksPotongan,
                                    aktif: aktif,
                                    cabangIds: cabangDipilih.toList(),
                                    dibuatPada: sekarang,
                                    diperbaruiPada: sekarang,
                                  )
                                : diskonLama.salinDengan(
                                    nama: nama,
                                    tipe: tipe,
                                    nilai: tipe == 'persen'
                                        ? nilai.clamp(1, 100)
                                        : nilai,
                                    minimalBelanja: minBelanja,
                                    maksimalPotongan: maksPotongan,
                                    aktif: aktif,
                                    cabangIds: cabangDipilih.toList(),
                                    diperbaruiPada: sekarang,
                                  );

                            final res =
                                await LayananToko.instansi.simpanDiskon(diskon);
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (!mounted) return;
                            NotifikasiPopup.tampilkan(context, res.pesan);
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
                      : const Text('Simpan Diskon'),
                ),
                if (diskonLama != null) ...[
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final res =
                          await LayananToko.instansi.hapusDiskon(diskonLama);
                      if (ctx.mounted) Navigator.pop(ctx);
                      if (!mounted) return;
                      NotifikasiPopup.tampilkan(context, res.pesan);
                      await _muatData();
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: TemaAplikasi.merahBahaya,
                      side: const BorderSide(color: TemaAplikasi.merahBahaya),
                    ),
                    icon: const Icon(Icons.delete_outline_rounded),
                    label: const Text('Hapus Diskon'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kelola Diskon')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _bukaFormDiskon(),
        backgroundColor: TemaAplikasi.biruUtama,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Tambah Diskon'),
      ),
      body: _memuat
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: BannerKonteksToko(
                    namaBrand: widget.brand.nama,
                    namaCabang: widget.cabangAktif.nama,
                    margin: const EdgeInsets.only(bottom: 4),
                  ),
                ),
                Expanded(
                  child: _daftar.isEmpty
                      ? const Center(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: Text(
                              'Belum ada promo diskon.\nKasir hanya dapat memilih diskon aktif yang Anda buat di sini.',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 10, 16, 96),
                  itemCount: _daftar.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, i) {
                    final d = _daftar[i];
                    final teksNilai = d.apakahPersen
                        ? '${d.nilai}%'
                        : UtilKeamanan.formatRupiah(d.nilai);
                    return KartuKontainer(
                      padding: const EdgeInsets.all(14),
                      saatDitekan: () => _bukaFormDiskon(diskonLama: d),
                      anak: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: TemaAplikasi.biruMuda,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.local_offer_outlined,
                              color: TemaAplikasi.biruUtama,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${d.nama} ($teksNilai)',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                  ),
                                ),
                                Text(
                                  [
                                    if (d.apakahPersen && d.maksimalPotongan > 0)
                                      'Maks. ${UtilKeamanan.formatRupiah(d.maksimalPotongan)}',
                                    if (d.minimalBelanja > 0)
                                      'Min. belanja ${UtilKeamanan.formatRupiah(d.minimalBelanja)}'
                                    else
                                      'Tanpa minimal belanja',
                                  ].join(' • '),
                                  style: const TextStyle(fontSize: 12.5),
                                ),
                              ],
                            ),
                          ),
                          Switch(
                            value: d.aktif,
                            activeTrackColor: TemaAplikasi.biruUtama,
                            onChanged: (v) async {
                              await LayananToko.instansi.simpanDiskon(
                                d.salinDengan(aktif: v),
                              );
                              await _muatData();
                            },
                          ),
                        ],
                      ),
                    );
                  },
                ),
                ),
              ],
            ),
    );
  }
}
