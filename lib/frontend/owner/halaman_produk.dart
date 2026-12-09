import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../backend/data/database_lokal.dart';
import '../../backend/layanan/layanan_toko.dart';
import '../../backend/layanan/util_keamanan.dart';
import '../../backend/layanan/util_qris.dart';
import '../../backend/model/model_brand.dart';
import '../../backend/model/model_produk.dart';
import '../../config/tema_aplikasi.dart';
import '../komponen/banner_konteks_toko.dart';
import '../komponen/kartu_kontainer.dart';
import '../komponen/notifikasi_popup.dart';

/// Halaman Kelola Produk mengikuti Brand aktif di Header Layer 2.
/// Tanpa sistem stok (pakai switch Tersedia/Habis), mendukung Foto terkompresi,
/// Grup Varian kustom, dan penempatan cabang yang langsung sinkron ke Mesin Kasir.
class HalamanProduk extends StatefulWidget {
  const HalamanProduk({
    super.key,
    required this.ownerId,
    required this.brand,
    required this.cabangAktif,
    this.modeStaffHanyaStatus = false,
  });

  final String ownerId;
  final Brand brand;
  final Cabang cabangAktif;
  final bool modeStaffHanyaStatus;

  @override
  State<HalamanProduk> createState() => _HalamanProdukState();
}

class _HalamanProdukState extends State<HalamanProduk> {
  List<Produk> _daftarProduk = [];
  List<Cabang> _cabangBrand = [];
  String _kategoriFilter = 'Semua';
  bool _memuat = true;

  @override
  void initState() {
    super.initState();
    _muatData();
  }

  Future<void> _muatData() async {
    setState(() => _memuat = true);
    final cabangs =
        await DatabaseLokal.instansi.ambilCabangAktif(brandId: widget.brand.id);
    final produks = widget.modeStaffHanyaStatus
        ? await LayananToko.instansi.ambilProdukUntukCabang(
            brandId: widget.brand.id,
            cabangId: widget.cabangAktif.id,
          )
        : await DatabaseLokal.instansi.ambilProdukBrand(widget.brand.id);

    if (!mounted) return;
    setState(() {
      _cabangBrand = cabangs;
      _daftarProduk = produks;
      _memuat = false;
    });
  }

  List<String> get _kategoriTersedia {
    final s = <String>{'Semua'};
    for (final p in _daftarProduk) {
      if (p.kategori.trim().isNotEmpty) s.add(p.kategori.trim());
    }
    return s.toList();
  }

  List<Produk> get _produkTampil {
    if (_kategoriFilter == 'Semua') return _daftarProduk;
    return _daftarProduk.where((p) => p.kategori == _kategoriFilter).toList();
  }

  Future<void> _bukaFormProduk({Produk? produkLama}) async {
    final ctrlNama = TextEditingController(text: produkLama?.nama ?? '');
    final ctrlKategori =
        TextEditingController(text: produkLama?.kategori ?? 'Menu Utama');
    final ctrlHarga = TextEditingController(
      text: produkLama != null
          ? UtilKeamanan.formatRibuan(produkLama.hargaDasar)
          : '',
    );
    final ctrlDeskripsi =
        TextEditingController(text: produkLama?.deskripsi ?? '');

    String? fotoBase64 = produkLama?.fotoBase64;
    bool sedangKompresFoto = false;
    String? errorForm;

    final varianEdit = List<GrupVarian>.from(produkLama?.daftarVarian ?? []);
    final idCabangValid = _cabangBrand.map((c) => c.id).toSet();
    final cabangAwal = (produkLama != null && produkLama.cabangIds.isNotEmpty)
        ? produkLama.cabangIds.where(idCabangValid.contains).toSet()
        : <String>{widget.cabangAktif.id};
    if (cabangAwal.isEmpty) cabangAwal.add(widget.cabangAktif.id);
    final cabangDipilih = Set<String>.from(cabangAwal);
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
                  produkLama == null ? 'Tambah Produk Baru' : 'Edit Produk',
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 14),

                // Foto Produk (Opsional & Terkompresi)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: TemaAplikasi.biruMuda.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: TemaAplikasi.garisTerang),
                  ),
                  child: Row(
                    children: [
                      _kotakThumbnail(
                        nama: ctrlNama.text,
                        fotoBase64: fotoBase64,
                        ukuran: 64,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Foto Produk (Opsional)',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              children: [
                                OutlinedButton.icon(
                                  onPressed: sedangKompresFoto
                                      ? null
                                      : () async {
                                          final file = await ImagePicker()
                                              .pickImage(
                                            source: ImageSource.gallery,
                                          );
                                          if (file == null) return;
                                          setModal(
                                            () => sedangKompresFoto = true,
                                          );
                                          final hasil = await UtilQris
                                              .kompresFotoProdukBase64(
                                            file.path,
                                          );
                                          setModal(() {
                                            sedangKompresFoto = false;
                                            if (hasil != null) {
                                              fotoBase64 = hasil;
                                            }
                                          });
                                        },
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(0, 34),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                    ),
                                  ),
                                  icon: const Icon(
                                    Icons.photo_library_outlined,
                                    size: 16,
                                  ),
                                  label: Text(
                                    sedangKompresFoto
                                        ? 'Mengompres...'
                                        : 'Pilih Foto',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                                if (fotoBase64 != null &&
                                    fotoBase64!.isNotEmpty)
                                  TextButton(
                                    onPressed: () =>
                                        setModal(() => fotoBase64 = null),
                                    style: TextButton.styleFrom(
                                      foregroundColor: TemaAplikasi.merahBahaya,
                                      minimumSize: const Size(0, 34),
                                    ),
                                    child: const Text(
                                      'Hapus Foto',
                                      style: TextStyle(fontSize: 12),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),
                TextField(
                  controller: ctrlNama,
                  textCapitalization: TextCapitalization.words,
                  onChanged: (_) => setModal(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Nama Produk *',
                    hintText: 'Contoh: Kopi Susu Gula Aren',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: ctrlKategori,
                  textCapitalization: TextCapitalization.words,
                  onChanged: (_) => setModal(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Kategori Produk *',
                    hintText: 'Pilih di bawah atau ketik kategori baru',
                  ),
                ),
                if (_kategoriTersedia.length > 1) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: _kategoriTersedia
                        .where((k) => k != 'Semua')
                        .map((kat) {
                      final terpilih = ctrlKategori.text.trim().toLowerCase() ==
                          kat.toLowerCase();
                      return ChoiceChip(
                        label: Text(
                          kat,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight:
                                terpilih ? FontWeight.w700 : FontWeight.w500,
                          ),
                        ),
                        selected: terpilih,
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) {
                          setModal(() {
                            ctrlKategori.text = kat;
                            ctrlKategori.selection = TextSelection.fromPosition(
                              TextPosition(offset: kat.length),
                            );
                          });
                        },
                      );
                    }).toList(),
                  ),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: ctrlHarga,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FormatterRupiah()],
                  decoration: const InputDecoration(
                    labelText: 'Harga Produk *',
                    hintText: 'Misal: 15.000',
                    prefixText: 'Rp ',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: ctrlDeskripsi,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Deskripsi / Catatan Produk (Opsional)',
                    hintText: 'Bahan, ukuran, komposisi, dll.',
                  ),
                ),
                const SizedBox(height: 16),

                // Grup Varian / Opsi Kustom
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: TemaAplikasi.garisTerang),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Pilihan Varian (Opsional)',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () async {
                              final grupBaru = await _dialogTambahGrupVarian();
                              if (grupBaru != null) {
                                setModal(() => varianEdit.add(grupBaru));
                              }
                            },
                            style: TextButton.styleFrom(
                              minimumSize: const Size(0, 34),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                            ),
                            icon: const Icon(Icons.add_rounded, size: 18),
                            label: const Text('Tambah Varian'),
                          ),
                        ],
                      ),
                      if (varianEdit.isEmpty)
                        const Text(
                          'Tambahkan jika produk punya pilihan seperti Rasa, Ukuran, Suhu (Panas/Dingin), atau Topping.',
                          style: TextStyle(fontSize: 12.5, height: 1.4),
                        )
                      else
                        for (int i = 0; i < varianEdit.length; i++)
                          Container(
                            margin: const EdgeInsets.only(top: 8),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color:
                                  TemaAplikasi.biruMuda.withValues(alpha: 0.4),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${varianEdit[i].namaGrup} (${varianEdit[i].wajib ? "Wajib" : "Opsional"} • ${varianEdit[i].pilihBanyak ? "Pilih Banyak" : "Pilih 1"})',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        varianEdit[i]
                                            .daftarOpsi
                                            .map(
                                              (o) => o.tambahanHarga > 0
                                                  ? '${o.nama} (+${UtilKeamanan.formatRupiah(o.tambahanHarga)})'
                                                  : o.nama,
                                            )
                                            .join(', '),
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  onPressed: () =>
                                      setModal(() => varianEdit.removeAt(i)),
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                    color: TemaAplikasi.merahBahaya,
                                  ),
                                ),
                              ],
                            ),
                          ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // Penempatan Cabang
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: TemaAplikasi.garisTerang),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Penempatan Cabang',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          TextButton(
                            onPressed: () {
                              setModal(() {
                                if (cabangDipilih.length ==
                                    _cabangBrand.length) {
                                  cabangDipilih
                                    ..clear()
                                    ..add(widget.cabangAktif.id);
                                } else {
                                  cabangDipilih
                                      .addAll(_cabangBrand.map((c) => c.id));
                                }
                              });
                            },
                            style: TextButton.styleFrom(
                              minimumSize: const Size(0, 34),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                            ),
                            child: Text(
                              cabangDipilih.length == _cabangBrand.length
                                  ? 'Hanya Cabang Aktif'
                                  : 'Pilih Semua Cabang',
                            ),
                          ),
                        ],
                      ),
                      for (final c in _cabangBrand)
                        CheckboxListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          title: Text(
                            c.nama,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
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
                    ],
                  ),
                ),

                if (errorForm != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    errorForm!,
                    style: const TextStyle(
                      color: TemaAplikasi.merahBahaya,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ],

                const SizedBox(height: 18),
                ElevatedButton(
                  onPressed: sedangSimpan
                      ? null
                      : () async {
                          final nama = ctrlNama.text.trim();
                          final harga = int.tryParse(
                                ctrlHarga.text
                                    .replaceAll(RegExp(r'[^0-9]'), ''),
                              ) ??
                              0;
                          if (nama.isEmpty) {
                            setModal(
                              () => errorForm = 'Nama produk wajib diisi.',
                            );
                            return;
                          }
                          if (harga <= 0) {
                            setModal(
                              () => errorForm =
                                  'Harga dasar harus lebih dari Rp 0.',
                            );
                            return;
                          }

                          setModal(() => sedangSimpan = true);
                          try {
                            final sekarang = DateTime.now().toIso8601String();
                            final produk = produkLama == null
                                ? Produk(
                                    id: UtilKeamanan.buatUuid(),
                                    brandId: widget.brand.id,
                                    ownerId: widget.ownerId,
                                    nama: nama,
                                    kategori: ctrlKategori.text.trim().isEmpty
                                        ? 'Menu Utama'
                                        : ctrlKategori.text.trim(),
                                    hargaDasar: harga,
                                    deskripsi: ctrlDeskripsi.text.trim(),
                                    fotoBase64: fotoBase64,
                                    tersedia: true,
                                    daftarVarian: varianEdit,
                                    cabangIds: cabangDipilih.toList(),
                                    dibuatPada: sekarang,
                                    diperbaruiPada: sekarang,
                                  )
                                : produkLama.salinDengan(
                                    nama: nama,
                                    kategori: ctrlKategori.text.trim().isEmpty
                                        ? 'Menu Utama'
                                        : ctrlKategori.text.trim(),
                                    hargaDasar: harga,
                                    deskripsi: ctrlDeskripsi.text.trim(),
                                    fotoBase64: fotoBase64,
                                    hapusFoto: fotoBase64 == null,
                                    daftarVarian: varianEdit,
                                    cabangIds: cabangDipilih.toList(),
                                    diperbaruiPada: sekarang,
                                  );

                            final res =
                                await LayananToko.instansi.simpanProduk(produk);
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (!mounted) return;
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
                      : const Text('Simpan Produk'),
                ),
                if (produkLama != null) ...[
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final res =
                          await LayananToko.instansi.hapusProduk(produkLama);
                      if (ctx.mounted) Navigator.pop(ctx);
                      if (!mounted) return;
                      _pesan(res.pesan);
                      await _muatData();
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: TemaAplikasi.merahBahaya,
                      side: const BorderSide(color: TemaAplikasi.merahBahaya),
                    ),
                    icon: const Icon(Icons.delete_outline_rounded),
                    label: const Text('Hapus Produk'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<GrupVarian?> _dialogTambahGrupVarian({GrupVarian? grupLama}) async {
    final ctrlGrup = TextEditingController(text: grupLama?.namaGrup ?? '');
    final ctrlOpsi = TextEditingController();
    final ctrlHargaOpsi = TextEditingController();
    bool pilihBanyak = grupLama?.pilihBanyak ?? false;
    bool wajib = grupLama?.wajib ?? false;
    final daftarOpsi = List<OpsiVarian>.from(grupLama?.daftarOpsi ?? const []);
    String? errorVarian;

    return showModalBottomSheet<GrupVarian>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) {
          void tambahOpsiSekarang() {
            final nama = ctrlOpsi.text.trim();
            if (nama.isEmpty) {
              setModal(() => errorVarian = 'Isi nama opsi terlebih dahulu.');
              return;
            }
            final tambah = int.tryParse(
                  ctrlHargaOpsi.text.replaceAll(RegExp(r'[^0-9]'), ''),
                ) ??
                0;
            setModal(() {
              daftarOpsi.add(OpsiVarian(nama: nama, tambahanHarga: tambah));
              ctrlOpsi.clear();
              ctrlHargaOpsi.clear();
              errorVarian = null;
            });
          }

          return SafeArea(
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
                    grupLama == null
                        ? 'Tambah Pilihan Varian'
                        : 'Edit Pilihan Varian',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Pilih template cepat di bawah atau ketik sendiri sesuai menu Anda.',
                    style: TextStyle(fontSize: 12.5),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final tpl in const [
                        (
                          nama: 'Suhu',
                          wajib: true,
                          banyak: false,
                          opsi: ['Panas', 'Dingin'],
                        ),
                        (
                          nama: 'Ukuran',
                          wajib: true,
                          banyak: false,
                          opsi: ['Regular', 'Large'],
                        ),
                        (
                          nama: 'Level Pedas',
                          wajib: false,
                          banyak: false,
                          opsi: ['Tidak Pedas', 'Sedang', 'Pedas'],
                        ),
                        (
                          nama: 'Topping',
                          wajib: false,
                          banyak: true,
                          opsi: ['Keju', 'Coklat'],
                        ),
                      ])
                        ActionChip(
                          label: Text(tpl.nama),
                          visualDensity: VisualDensity.compact,
                          onPressed: () {
                            setModal(() {
                              ctrlGrup.text = tpl.nama;
                              wajib = tpl.wajib;
                              pilihBanyak = tpl.banyak;
                              daftarOpsi
                                ..clear()
                                ..addAll(
                                  tpl.opsi.map(
                                    (o) => OpsiVarian(nama: o),
                                  ),
                                );
                              errorVarian = null;
                            });
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: ctrlGrup,
                    textCapitalization: TextCapitalization.words,
                    onChanged: (_) {
                      if (errorVarian != null) {
                        setModal(() => errorVarian = null);
                      }
                    },
                    decoration: const InputDecoration(
                      labelText: 'Jenis Varian *',
                      hintText: 'Contoh: Suhu, Ukuran, Rasa, Topping',
                    ),
                  ),
                  const SizedBox(height: 6),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Pelanggan wajib memilih?'),
                    subtitle: const Text(
                      'Jika aktif, kasir wajib pilih minimal 1 pilihan',
                      style: TextStyle(fontSize: 12),
                    ),
                    value: wajib,
                    onChanged: (v) => setModal(() => wajib = v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Boleh pilih lebih dari satu?'),
                    subtitle: const Text(
                      'Cocok untuk topping atau tambahan',
                      style: TextStyle(fontSize: 12),
                    ),
                    value: pilihBanyak,
                    onChanged: (v) => setModal(() => pilihBanyak = v),
                  ),
                  const Divider(height: 20),
                  const Text(
                    'Isi Pilihan yang Tersedia',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: TextField(
                          controller: ctrlOpsi,
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) => tambahOpsiSekarang(),
                          decoration: const InputDecoration(
                            labelText: 'Nama Pilihan',
                            hintText: 'Misal: Dingin / Large',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: ctrlHargaOpsi,
                          keyboardType: TextInputType.number,
                          inputFormatters: [FormatterRupiah()],
                          decoration: const InputDecoration(
                            labelText: '+Harga',
                            hintText: '0 = gratis',
                            prefixText: 'Rp ',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: tambahOpsiSekarang,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(double.infinity, 44),
                    ),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Tambahkan Pilihan'),
                  ),
                  if (daftarOpsi.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: List.generate(daftarOpsi.length, (i) {
                        final o = daftarOpsi[i];
                        return Chip(
                          label: Text(
                            o.tambahanHarga > 0
                                ? '${o.nama} (+${UtilKeamanan.formatRupiah(o.tambahanHarga)})'
                                : o.nama,
                          ),
                          onDeleted: () =>
                              setModal(() => daftarOpsi.removeAt(i)),
                        );
                      }),
                    ),
                  ],
                  if (errorVarian != null) ...[
                    const SizedBox(height: 12),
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
                        errorVarian!,
                        style: const TextStyle(
                          color: TemaAplikasi.merahBahaya,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  ElevatedButton(
                    onPressed: () {
                      final namaGrup = ctrlGrup.text.trim();
                      if (namaGrup.isEmpty) {
                        setModal(
                          () => errorVarian = 'Nama grup varian wajib diisi.',
                        );
                        return;
                      }
                      // Jika pengguna sudah mengetik opsi di kolom tapi lupa tekan "+ Tambah",
                      // langsung masukkan otomatis agar tidak gagal diam-diam.
                      final sisaOpsi = ctrlOpsi.text.trim();
                      if (sisaOpsi.isNotEmpty) {
                        final tambah = int.tryParse(
                              ctrlHargaOpsi.text
                                  .replaceAll(RegExp(r'[^0-9]'), ''),
                            ) ??
                            0;
                        daftarOpsi.add(
                          OpsiVarian(nama: sisaOpsi, tambahanHarga: tambah),
                        );
                        ctrlOpsi.clear();
                        ctrlHargaOpsi.clear();
                      }
                      if (daftarOpsi.isEmpty) {
                        setModal(
                          () => errorVarian =
                              'Tambahkan minimal 1 opsi varian terlebih dahulu.',
                        );
                        return;
                      }
                      Navigator.pop(
                        ctx,
                        GrupVarian(
                          namaGrup: namaGrup,
                          pilihBanyak: pilihBanyak,
                          wajib: wajib,
                          daftarOpsi: daftarOpsi,
                        ),
                      );
                    },
                    child: const Text('Simpan Grup Varian'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _kotakThumbnail({
    required String nama,
    required String? fotoBase64,
    double ukuran = 54,
  }) {
    final inisial =
        nama.trim().isNotEmpty ? nama.trim()[0].toUpperCase() : 'P';
    if (fotoBase64 != null && fotoBase64.trim().isNotEmpty) {
      try {
        return ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.memory(
            base64Decode(fotoBase64),
            width: ukuran,
            height: ukuran,
            fit: BoxFit.cover,
            gaplessPlayback: true,
          ),
        );
      } catch (_) {}
    }
    return Container(
      width: ukuran,
      height: ukuran,
      decoration: BoxDecoration(
        color: TemaAplikasi.biruMuda,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Center(
        child: Text(
          inisial,
          style: TextStyle(
            fontSize: ukuran * 0.38,
            fontWeight: FontWeight.w900,
            color: TemaAplikasi.biruUtama,
          ),
        ),
      ),
    );
  }

  void _pesan(String teks) {
    NotifikasiPopup.tampilkan(context, teks);
  }

  @override
  Widget build(BuildContext context) {
    final produkTampil = _produkTampil;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.modeStaffHanyaStatus ? 'Status Produk' : 'Kelola Produk',
        ),
      ),
      floatingActionButton: widget.modeStaffHanyaStatus
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _bukaFormProduk(),
              backgroundColor: TemaAplikasi.biruUtama,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Tambah Produk'),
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
                    margin: const EdgeInsets.only(bottom: 6),
                  ),
                ),
                if (_daftarProduk.isNotEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                    decoration: const BoxDecoration(
                      border: Border(
                        bottom: BorderSide(color: TemaAplikasi.garisTerang),
                      ),
                    ),
                    child: SizedBox(
                      height: 36,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _kategoriTersedia.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (_, i) {
                          final kat = _kategoriTersedia[i];
                          return ChoiceChip(
                            label: Text(kat),
                            selected: kat == _kategoriFilter,
                            visualDensity: VisualDensity.compact,
                            onSelected: (_) =>
                                setState(() => _kategoriFilter = kat),
                          );
                        },
                      ),
                    ),
                  ),
                Expanded(
                  child: produkTampil.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 420),
                              child: KartuKontainer(
                                padding: const EdgeInsets.all(24),
                                anak: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(14),
                                      decoration: const BoxDecoration(
                                        color: TemaAplikasi.biruMuda,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.inventory_2_outlined,
                                        size: 32,
                                        color: TemaAplikasi.biruUtama,
                                      ),
                                    ),
                                    const SizedBox(height: 14),
                                    Text(
                                      widget.modeStaffHanyaStatus
                                          ? 'Belum Ada Produk di Cabang Ini'
                                          : 'Belum Ada Produk',
                                      style: const TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      widget.modeStaffHanyaStatus
                                          ? 'Owner belum menempatkan produk pada cabang ${widget.cabangAktif.nama}.'
                                          : 'Tambahkan produk pertama untuk Brand ${widget.brand.nama} agar langsung muncul di Mesin Kasir.',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        height: 1.45,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
                          itemCount: produkTampil.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (_, i) {
                            final p = produkTampil[i];
                            final jmlCabang = p.cabangIds.isEmpty
                                ? _cabangBrand.length
                                : p.cabangIds.length;

                            return KartuKontainer(
                              padding: const EdgeInsets.all(14),
                              saatDitekan: widget.modeStaffHanyaStatus
                                  ? null
                                  : () => _bukaFormProduk(produkLama: p),
                              anak: Row(
                                children: [
                                  _kotakThumbnail(
                                    nama: p.nama,
                                    fotoBase64: p.fotoBase64,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          p.nama,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 15,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          UtilKeamanan.formatRupiah(
                                            p.hargaDasar,
                                          ),
                                          style: const TextStyle(
                                            fontSize: 14,
                                            color: TemaAplikasi.biruUtama,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Wrap(
                                          spacing: 6,
                                          runSpacing: 4,
                                          children: [
                                            _badgeInfo(p.kategori),
                                            if (!widget.modeStaffHanyaStatus)
                                              _badgeInfo('$jmlCabang Cabang'),
                                            if (p.punyaVarian)
                                              _badgeInfo(
                                                '${p.daftarVarian.length} Varian',
                                              ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Switch(
                                        value: p.tersedia,
                                        activeTrackColor:
                                            TemaAplikasi.biruUtama,
                                        onChanged: (v) async {
                                          final res = await LayananToko.instansi
                                              .ubahKetersediaanProduk(p, v);
                                          _pesan(res.pesan);
                                          await _muatData();
                                        },
                                      ),
                                      Text(
                                        p.tersedia ? 'Tersedia' : 'Habis',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                          color: p.tersedia
                                              ? TemaAplikasi.hijauSukses
                                              : TemaAplikasi.merahBahaya,
                                        ),
                                      ),
                                    ],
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

  Widget _badgeInfo(String teks) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: TemaAplikasi.biruMuda.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        teks,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: TemaAplikasi.biruTua,
        ),
      ),
    );
  }
}
