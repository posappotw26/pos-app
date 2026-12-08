import 'dart:convert';

import 'package:flutter/material.dart';

import '../../backend/data/database_lokal.dart';
import '../../backend/layanan/layanan_kasir.dart';
import '../../backend/layanan/layanan_sync.dart';
import '../../backend/layanan/layanan_toko.dart';
import '../../backend/layanan/util_keamanan.dart';
import '../../backend/model/model_brand.dart';
import '../../backend/model/model_diskon.dart';
import '../../backend/model/model_produk.dart';
import '../../backend/model/model_transaksi.dart';
import '../../config/tema_aplikasi.dart';
import '../komponen/kartu_kontainer.dart';
import 'halaman_detail_pesanan.dart';

/// Tampilan Mesin Kasir 100% sama antara Owner dan Staff.
/// Otomatis ter-refresh secara reaktif setiap ada perubahan produk, status tersedia/habis,
/// perpindahan cabang, maupun sinkronisasi data.
class TampilanKasir extends StatefulWidget {
  const TampilanKasir({
    super.key,
    required this.brand,
    required this.cabang,
    required this.ownerId,
    required this.namaKasir,
    required this.peranKasir,
    this.aktifDiTab = true,
    this.shiftAktif,
    this.tampilkanToggleShiftOwner = false,
    this.saatToggleShiftOwner,
    this.saatTransaksiSelesai,
  });

  final Brand brand;
  final Cabang cabang;
  final String ownerId;
  final String namaKasir;
  final String peranKasir;
  final bool aktifDiTab;
  final ShiftKasir? shiftAktif;
  final bool tampilkanToggleShiftOwner;
  final VoidCallback? saatToggleShiftOwner;
  final VoidCallback? saatTransaksiSelesai;

  @override
  State<TampilanKasir> createState() => _TampilanKasirState();
}

class _TampilanKasirState extends State<TampilanKasir> {
  final TextEditingController _ctrlCari = TextEditingController();
  List<Produk> _produkTersedia = [];
  int _jumlahProdukHabis = 0;
  List<PesananPending> _daftarPending = [];
  final List<ItemKeranjang> _keranjang = [];
  Diskon? _diskonDipilih;
  String _kategoriAktif = 'Semua';
  bool _modeGrid = true;
  bool _memuat = true;

  int get _totalItem => _keranjang.fold(0, (s, e) => s + e.jumlah);
  int get _totalHarga => _keranjang.fold(0, (s, e) => s + e.subtotal);

  @override
  void initState() {
    super.initState();
    LayananToko.instansi.sinyalPerubahan.addListener(_saatDataTokoBerubah);
    _muatData();
  }

  @override
  void didUpdateWidget(covariant TampilanKasir oldWidget) {
    super.didUpdateWidget(oldWidget);
    final cabangBerubah = oldWidget.cabang.id != widget.cabang.id ||
        oldWidget.brand.id != widget.brand.id;
    if (cabangBerubah) {
      _keranjang.clear();
      _diskonDipilih = null;
      _kategoriAktif = 'Semua';
      _muatData();
    } else if (!oldWidget.aktifDiTab && widget.aktifDiTab) {
      // Segarkan otomatis setiap kali pengguna berpindah masuk ke tab Mesin Kasir
      _muatData(tampilkanLoading: false);
    }
  }

  @override
  void dispose() {
    LayananToko.instansi.sinyalPerubahan.removeListener(_saatDataTokoBerubah);
    _ctrlCari.dispose();
    super.dispose();
  }

  void _saatDataTokoBerubah() {
    _muatData(tampilkanLoading: false);
  }

  Future<void> _muatData({bool tampilkanLoading = true}) async {
    if (tampilkanLoading && mounted) {
      setState(() => _memuat = true);
    }

    final semuaDiCabang = await LayananToko.instansi.ambilProdukUntukCabang(
      brandId: widget.brand.id,
      cabangId: widget.cabang.id,
    );
    final pendings =
        await LayananKasir.instansi.ambilDaftarPending(widget.cabang.id);

    if (!mounted) return;
    final tersedia = semuaDiCabang.where((p) => p.tersedia).toList();
    final habis = semuaDiCabang.length - tersedia.length;

    // Bersihkan item di keranjang jika produknya baru saja dihapus atau ditandai Habis
    final idTersedia = tersedia.map((p) => p.id).toSet();

    setState(() {
      _produkTersedia = tersedia;
      _jumlahProdukHabis = habis;
      _daftarPending = pendings;
      _keranjang.removeWhere((item) => !idTersedia.contains(item.produkId));
      if (_kategoriAktif != 'Semua' &&
          !_daftarKategoriDari(tersedia).contains(_kategoriAktif)) {
        _kategoriAktif = 'Semua';
      }
      _memuat = false;
    });
  }

  Future<void> _tarikSegarkanDariServer() async {
    final online = await UtilKeamanan.cekKoneksiInternet();
    if (online) {
      if (widget.peranKasir == 'staff') {
        final lokal = DatabaseLokal.instansi;
        final kode = await lokal.ambilNilaiSesi('staff_kode_aktif') ??
            widget.cabang.kodeCabang;
        final perangkat =
            await lokal.ambilNilaiSesi('id_perangkat_unik') ?? 'perangkat-kasir';
        await LayananSync.instansi.sinkronkanStaff(
          cabangId: widget.cabang.id,
          kodeLokal: kode,
          perangkatId: perangkat,
        );
      } else {
        await LayananSync.instansi.sinkronkanSemuaOwner();
      }
    }
    await _muatData(tampilkanLoading: false);
  }

  List<String> _daftarKategoriDari(List<Produk> sumber) {
    final setKat = <String>{'Semua'};
    for (final p in sumber) {
      if (p.kategori.trim().isNotEmpty) setKat.add(p.kategori.trim());
    }
    return setKat.toList();
  }

  List<String> get _daftarKategori => _daftarKategoriDari(_produkTersedia);

  List<Produk> get _produkTersaring {
    final kueri = _ctrlCari.text.trim().toLowerCase();
    return _produkTersedia.where((p) {
      final cocokKat =
          _kategoriAktif == 'Semua' || p.kategori == _kategoriAktif;
      final cocokCari =
          kueri.isEmpty || p.nama.toLowerCase().contains(kueri);
      return cocokKat && cocokCari;
    }).toList();
  }

  int _jumlahProdukTanpaVarian(String produkId) {
    final kunci = 'plain_$produkId';
    final idx = _keranjang.indexWhere((e) => e.kunciUnik == kunci);
    return idx == -1 ? 0 : _keranjang[idx].jumlah;
  }

  void _ubahQtyTanpaVarian(Produk produk, int delta) {
    final kunci = 'plain_${produk.id}';
    setState(() {
      final idx = _keranjang.indexWhere((e) => e.kunciUnik == kunci);
      if (idx == -1) {
        if (delta > 0) {
          _keranjang.add(
            ItemKeranjang(
              kunciUnik: kunci,
              produkId: produk.id,
              namaProduk: produk.nama,
              hargaSatuan: produk.hargaDasar,
              jumlah: delta,
            ),
          );
        }
      } else {
        final baru = _keranjang[idx].jumlah + delta;
        if (baru <= 0) {
          _keranjang.removeAt(idx);
        } else {
          _keranjang[idx] = _keranjang[idx].salinDengan(jumlah: baru);
        }
      }
    });
  }

  Future<void> _tapProduk(Produk produk) async {
    if (!produk.punyaVarian) {
      _ubahQtyTanpaVarian(produk, 1);
      return;
    }

    final pilihan = <int, Set<int>>{};
    for (int i = 0; i < produk.daftarVarian.length; i++) {
      pilihan[i] = <int>{};
      if (produk.daftarVarian[i].wajib &&
          produk.daftarVarian[i].daftarOpsi.isNotEmpty) {
        pilihan[i]!.add(0);
      }
    }

    final hasilItem = await showModalBottomSheet<ItemKeranjang>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) {
          int tambahan = 0;
          final namaVarian = <String>[];
          bool semuaWajibTerpenuhi = true;

          for (int g = 0; g < produk.daftarVarian.length; g++) {
            final grup = produk.daftarVarian[g];
            final terpilih = pilihan[g] ?? {};
            if (grup.wajib && terpilih.isEmpty) {
              semuaWajibTerpenuhi = false;
            }
            for (final idxOpsi in terpilih) {
              if (idxOpsi < grup.daftarOpsi.length) {
                final opsi = grup.daftarOpsi[idxOpsi];
                tambahan += opsi.tambahanHarga;
                namaVarian.add(opsi.nama);
              }
            }
          }

          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    produk.nama,
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Harga dasar: ${UtilKeamanan.formatRupiah(produk.hargaDasar)}',
                    style: const TextStyle(
                      color: TemaAplikasi.biruUtama,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (produk.deskripsi.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      produk.deskripsi,
                      style: const TextStyle(fontSize: 13, height: 1.4),
                    ),
                  ],
                  const Divider(height: 24),
                  for (int g = 0; g < produk.daftarVarian.length; g++) ...[
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            produk.daftarVarian[g].namaGrup,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: produk.daftarVarian[g].wajib
                                ? TemaAplikasi.biruMuda
                                : Colors.grey.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '${produk.daftarVarian[g].wajib ? "Wajib" : "Opsional"} • ${produk.daftarVarian[g].pilihBanyak ? "Pilih Banyak" : "Pilih 1"}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: produk.daftarVarian[g].wajib
                                  ? TemaAplikasi.biruTua
                                  : TemaAplikasi.teksSekunderTerang,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: List.generate(
                        produk.daftarVarian[g].daftarOpsi.length,
                        (o) {
                          final opsi = produk.daftarVarian[g].daftarOpsi[o];
                          final aktif = pilihan[g]!.contains(o);
                          final labelHarga = opsi.tambahanHarga > 0
                              ? ' (+${UtilKeamanan.formatRupiah(opsi.tambahanHarga)})'
                              : '';
                          return FilterChip(
                            selected: aktif,
                            label: Text('${opsi.nama}$labelHarga'),
                            onSelected: (dipilih) {
                              setModal(() {
                                if (produk.daftarVarian[g].pilihBanyak) {
                                  if (dipilih) {
                                    pilihan[g]!.add(o);
                                  } else {
                                    pilihan[g]!.remove(o);
                                  }
                                } else {
                                  pilihan[g]!.clear();
                                  if (dipilih || produk.daftarVarian[g].wajib) {
                                    pilihan[g]!.add(o);
                                  }
                                }
                              });
                            },
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  ElevatedButton(
                    onPressed: semuaWajibTerpenuhi
                        ? () {
                            final kunci =
                                '${produk.id}_${namaVarian.join("_")}';
                            Navigator.pop(
                              ctx,
                              ItemKeranjang(
                                kunciUnik: kunci,
                                produkId: produk.id,
                                namaProduk: produk.nama,
                                hargaSatuan: produk.hargaDasar,
                                varianTerpilih: namaVarian,
                                tambahanHarga: tambahan,
                                jumlah: 1,
                              ),
                            );
                          }
                        : null,
                    child: Text(
                      'Tambah ke Pesanan • ${UtilKeamanan.formatRupiah(produk.hargaDasar + tambahan)}',
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    if (hasilItem == null) return;
    setState(() {
      final idx =
          _keranjang.indexWhere((e) => e.kunciUnik == hasilItem.kunciUnik);
      if (idx == -1) {
        _keranjang.add(hasilItem);
      } else {
        _keranjang[idx] =
            _keranjang[idx].salinDengan(jumlah: _keranjang[idx].jumlah + 1);
      }
    });
  }

  Future<void> _bukaDaftarPending() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Pesanan Pending (${_daftarPending.length})',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              if (_daftarPending.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    'Belum ada pesanan yang ditunda.',
                    textAlign: TextAlign.center,
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: _daftarPending.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, i) {
                      final p = _daftarPending[i];
                      return KartuKontainer(
                        padding: const EdgeInsets.all(14),
                        anak: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    p.label,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14.5,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${p.totalItem} Item • ${UtilKeamanan.formatRupiah(p.subtotal)}',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: TemaAplikasi.biruUtama,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            FilledButton.tonal(
                              onPressed: () async {
                                await LayananKasir.instansi.hapusPending(p.id);
                                if (!ctx.mounted) return;
                                setState(() {
                                  _keranjang
                                    ..clear()
                                    ..addAll(p.daftarItem);
                                  _daftarPending
                                      .removeWhere((e) => e.id == p.id);
                                });
                                Navigator.pop(ctx);
                              },
                              child: const Text('Muat'),
                            ),
                            const SizedBox(width: 4),
                            IconButton(
                              onPressed: () async {
                                await LayananKasir.instansi.hapusPending(p.id);
                                if (!ctx.mounted) return;
                                setState(() {
                                  _daftarPending
                                      .removeWhere((e) => e.id == p.id);
                                });
                                Navigator.pop(ctx);
                              },
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                color: TemaAplikasi.merahBahaya,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _bukaDetailPesanan() async {
    if (_keranjang.isEmpty) return;
    final hasil = await Navigator.of(context).push<HasilDetailPesanan>(
      MaterialPageRoute(
        builder: (_) => HalamanDetailPesanan(
          brand: widget.brand,
          cabang: widget.cabang,
          ownerId: widget.ownerId,
          namaKasir: widget.namaKasir,
          peranKasir: widget.peranKasir,
          shiftId: widget.shiftAktif?.id,
          daftarItemAwal: _keranjang,
          diskonAwal: _diskonDipilih,
        ),
      ),
    );

    if (!mounted) return;
    if (hasil != null) {
      setState(() {
        if (hasil.sudahLunas || hasil.sudahDipending) {
          _keranjang.clear();
          _diskonDipilih = null;
        } else {
          _keranjang
            ..clear()
            ..addAll(hasil.daftarItem);
          _diskonDipilih = hasil.diskonDipilih;
        }
      });
      await _muatData(tampilkanLoading: false);
      if (hasil.sudahLunas) {
        widget.saatTransaksiSelesai?.call();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final temaGelap = Theme.of(context).brightness == Brightness.dark;
    final warnaGaris =
        temaGelap ? TemaAplikasi.garisGelap : TemaAplikasi.garisTerang;
    final lebar = MediaQuery.of(context).size.width;
    final kolomGrid = lebar >= 960 ? 4 : (lebar >= 640 ? 3 : 2);
    final produkTampil = _produkTersaring;

    return Stack(
      children: [
        Column(
          children: [
            // Panel Kontrol Atas (Simetris & Rapi)
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              decoration: BoxDecoration(
                color: temaGelap
                    ? TemaAplikasi.permukaanGelap
                    : TemaAplikasi.permukaanTerang,
                border: Border(
                  bottom: BorderSide(color: warnaGaris, width: 1),
                ),
              ),
              child: Column(
                children: [
                  // Baris 1: Pencarian + Pending + Toggle Grid/List (tinggi seragam 46px)
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 46,
                          child: TextField(
                            controller: _ctrlCari,
                            onChanged: (_) => setState(() {}),
                            decoration: InputDecoration(
                              hintText: 'Cari nama produk...',
                              prefixIcon:
                                  const Icon(Icons.search_rounded, size: 20),
                              suffixIcon: _ctrlCari.text.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(
                                        Icons.close_rounded,
                                        size: 18,
                                      ),
                                      onPressed: () {
                                        _ctrlCari.clear();
                                        setState(() {});
                                      },
                                    )
                                  : null,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 0,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        height: 46,
                        child: OutlinedButton.icon(
                          onPressed: _bukaDaftarPending,
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 46),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          icon: const Icon(
                            Icons.pause_circle_outline_rounded,
                            size: 19,
                          ),
                          label: Text(
                            'Pending (${_daftarPending.length})',
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 46,
                        height: 46,
                        child: OutlinedButton(
                          onPressed: () =>
                              setState(() => _modeGrid = !_modeGrid),
                          style: OutlinedButton.styleFrom(
                            minimumSize: Size.zero,
                            padding: EdgeInsets.zero,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Icon(
                            _modeGrid
                                ? Icons.view_list_rounded
                                : Icons.grid_view_rounded,
                            size: 21,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  // Baris 2: Filter Kategori + Tombol Shift Owner
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 36,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: _daftarKategori.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: 8),
                            itemBuilder: (_, i) {
                              final kat = _daftarKategori[i];
                              final aktif = kat == _kategoriAktif;
                              return ChoiceChip(
                                label: Text(
                                  kat,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: aktif
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                  ),
                                ),
                                selected: aktif,
                                visualDensity: VisualDensity.compact,
                                onSelected: (_) =>
                                    setState(() => _kategoriAktif = kat),
                              );
                            },
                          ),
                        ),
                      ),
                      if (widget.tampilkanToggleShiftOwner &&
                          widget.saatToggleShiftOwner != null) ...[
                        const SizedBox(width: 8),
                        SizedBox(
                          height: 36,
                          child: OutlinedButton.icon(
                            onPressed: widget.saatToggleShiftOwner,
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 36),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 10),
                              foregroundColor: widget.shiftAktif != null
                                  ? TemaAplikasi.merahBahaya
                                  : TemaAplikasi.biruUtama,
                              side: BorderSide(
                                color: widget.shiftAktif != null
                                    ? TemaAplikasi.merahBahaya
                                    : TemaAplikasi.biruUtama,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            icon: Icon(
                              widget.shiftAktif != null
                                  ? Icons.stop_circle_outlined
                                  : Icons.play_circle_outline,
                              size: 16,
                            ),
                            label: Text(
                              widget.shiftAktif != null
                                  ? 'Akhiri Shift'
                                  : 'Mulai Shift',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),

            // Area Daftar Produk
            Expanded(
              child: _memuat
                  ? const Center(child: CircularProgressIndicator())
                  : RefreshIndicator(
                      onRefresh: _tarikSegarkanDariServer,
                      child: produkTampil.isEmpty
                          ? ListView(
                              padding:
                                  const EdgeInsets.fromLTRB(20, 40, 20, 120),
                              children: [
                                Center(
                                  child: ConstrainedBox(
                                    constraints:
                                        const BoxConstraints(maxWidth: 440),
                                    child: KartuKontainer(
                                      padding: const EdgeInsets.all(24),
                                      anak: Column(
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
                                            _produkTersedia.isEmpty
                                                ? (_jumlahProdukHabis > 0
                                                    ? 'Semua Produk Sedang Habis'
                                                    : 'Belum Ada Produk di Cabang Ini')
                                                : 'Produk Tidak Ditemukan',
                                            textAlign: TextAlign.center,
                                            style: const TextStyle(
                                              fontSize: 16.5,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          Text(
                                            _produkTersedia.isEmpty
                                                ? (_jumlahProdukHabis > 0
                                                    ? 'Terdapat $_jumlahProdukHabis produk di cabang ini yang sedang ditandai "Habis". Ubah switch menjadi "Tersedia" di menu Produk untuk menampilkannya.'
                                                    : 'Tambahkan produk melalui menu Tab Home → Kelola Produk, atau tarik layar ke bawah untuk menyinkronkan data terbaru.')
                                                : 'Tidak ada produk yang cocok dengan kata kunci atau kategori yang dipilih.',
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
                              ],
                            )
                          : _modeGrid
                              ? GridView.builder(
                                  padding: EdgeInsets.fromLTRB(
                                    16,
                                    14,
                                    16,
                                    _totalItem > 0 ? 182 : 114,
                                  ),
                                  gridDelegate:
                                      SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: kolomGrid,
                                    crossAxisSpacing: 12,
                                    mainAxisSpacing: 12,
                                    mainAxisExtent: 224,
                                  ),
                                  itemCount: produkTampil.length,
                                  itemBuilder: (_, i) =>
                                      _kartuProdukGrid(produkTampil[i]),
                                )
                              : ListView.separated(
                                  padding: EdgeInsets.fromLTRB(
                                    16,
                                    14,
                                    16,
                                    _totalItem > 0 ? 182 : 114,
                                  ),
                                  itemCount: produkTampil.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(height: 10),
                                  itemBuilder: (_, i) =>
                                      _kartuProdukList(produkTampil[i]),
                                ),
                    ),
            ),
          ],
        ),

        // Bar Preview Pesanan Melayang di atas Floating Bottom Navbar
        if (_totalItem > 0)
          Positioned(
            left: 16,
            right: 16,
            bottom: 92,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Material(
                  color: TemaAplikasi.biruUtama,
                  elevation: 8,
                  shadowColor: TemaAplikasi.biruTua.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(18),
                  child: InkWell(
                    onTap: _bukaDetailPesanan,
                    borderRadius: BorderRadius.circular(18),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 13,
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '$_totalItem Item',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              UtilKeamanan.formatRupiah(_totalHarga),
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w900,
                                fontSize: 16,
                              ),
                            ),
                          ),
                          const Text(
                            'Detail Pesanan',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.arrow_forward_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _visualProduk(Produk p, {required double tinggi, double radius = 12}) {
    final inisial =
        p.nama.trim().isNotEmpty ? p.nama.trim()[0].toUpperCase() : 'P';

    Widget konten;
    if (p.punyaFoto) {
      try {
        final bytes = base64Decode(p.fotoBase64!);
        konten = ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: Image.memory(
            bytes,
            width: double.infinity,
            height: tinggi,
            fit: BoxFit.cover,
            gaplessPlayback: true,
          ),
        );
      } catch (_) {
        konten = _kotakInisial(inisial, tinggi, radius);
      }
    } else {
      konten = _kotakInisial(inisial, tinggi, radius);
    }

    return SizedBox(
      height: tinggi,
      child: Stack(
        fit: StackFit.expand,
        children: [
          konten,
          if (p.punyaVarian)
            Positioned(
              top: 6,
              right: 6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: TemaAplikasi.biruTua.withValues(alpha: 0.88),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  'Varian',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _kotakInisial(String inisial, double tinggi, double radius) {
    return Container(
      height: tinggi,
      decoration: BoxDecoration(
        color: TemaAplikasi.biruMuda,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Center(
        child: Text(
          inisial,
          style: const TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w900,
            color: TemaAplikasi.biruUtama,
          ),
        ),
      ),
    );
  }

  Widget _kartuProdukGrid(Produk p) {
    final qty = p.punyaVarian ? 0 : _jumlahProdukTanpaVarian(p.id);

    return KartuKontainer(
      padding: const EdgeInsets.all(12),
      saatDitekan: () => _tapProduk(p),
      anak: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _visualProduk(p, tinggi: 86),
          const SizedBox(height: 8),
          SizedBox(
            height: 36,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                p.nama,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                  height: 1.25,
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            UtilKeamanan.formatRupiah(p.hargaDasar),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              color: TemaAplikasi.biruUtama,
              fontSize: 13.5,
            ),
          ),
          const Spacer(),
          // Area aksi bawah selalu setinggi 34px agar semua kartu simetris sempurna
          SizedBox(
            height: 34,
            child: (!p.punyaVarian && qty > 0)
                ? Container(
                    decoration: BoxDecoration(
                      color: TemaAplikasi.biruMuda,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _tombolMini(
                          Icons.remove_rounded,
                          () => _ubahQtyTanpaVarian(p, -1),
                        ),
                        Text(
                          '$qty',
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 14,
                            color: TemaAplikasi.biruTua,
                          ),
                        ),
                        _tombolMini(
                          Icons.add_rounded,
                          () => _ubahQtyTanpaVarian(p, 1),
                        ),
                      ],
                    ),
                  )
                : Container(
                    decoration: BoxDecoration(
                      color: TemaAplikasi.biruMuda.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: TemaAplikasi.garisTerang,
                      ),
                    ),
                    child: Center(
                      child: Text(
                        p.punyaVarian ? 'Pilih Varian' : '+ Tambah',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: TemaAplikasi.biruUtama,
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _kartuProdukList(Produk p) {
    final qty = p.punyaVarian ? 0 : _jumlahProdukTanpaVarian(p.id);

    return KartuKontainer(
      padding: const EdgeInsets.all(12),
      saatDitekan: () => _tapProduk(p),
      anak: Row(
        children: [
          SizedBox(
            width: 56,
            child: _visualProduk(p, tinggi: 56),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p.nama,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  p.kategori,
                  style: const TextStyle(
                    fontSize: 12,
                    color: TemaAplikasi.teksSekunderTerang,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  UtilKeamanan.formatRupiah(p.hargaDasar),
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    color: TemaAplikasi.biruUtama,
                    fontSize: 13.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          if (!p.punyaVarian && qty > 0)
            Container(
              height: 36,
              decoration: BoxDecoration(
                color: TemaAplikasi.biruMuda,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _tombolMini(
                    Icons.remove_rounded,
                    () => _ubahQtyTanpaVarian(p, -1),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Text(
                      '$qty',
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        color: TemaAplikasi.biruTua,
                      ),
                    ),
                  ),
                  _tombolMini(
                    Icons.add_rounded,
                    () => _ubahQtyTanpaVarian(p, 1),
                  ),
                ],
              ),
            )
          else
            Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: TemaAplikasi.biruMuda.withValues(alpha: 0.75),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: TemaAplikasi.garisTerang),
              ),
              child: Center(
                child: Text(
                  p.punyaVarian ? 'Varian' : '+ Tambah',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: TemaAplikasi.biruUtama,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _tombolMini(IconData ikon, VoidCallback aksi) {
    return InkWell(
      onTap: aksi,
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: 34,
        height: 34,
        child: Icon(ikon, size: 18, color: TemaAplikasi.biruUtama),
      ),
    );
  }
}
