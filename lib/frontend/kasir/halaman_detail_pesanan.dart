import 'package:flutter/material.dart';

import '../../backend/layanan/layanan_kasir.dart';
import '../../backend/layanan/layanan_mirror.dart';
import '../../backend/layanan/layanan_toko.dart';
import '../../backend/layanan/util_keamanan.dart';
import '../../backend/model/model_brand.dart';
import '../../backend/model/model_diskon.dart';
import '../../backend/model/model_pengaturan.dart';
import '../../backend/model/model_transaksi.dart';
import '../../config/tema_aplikasi.dart';
import '../komponen/kartu_kontainer.dart';
import '../komponen/notifikasi_popup.dart';
import '../komponen/tampilan_qris.dart';
import 'halaman_bayar_sukses.dart';

class HasilDetailPesanan {
  const HasilDetailPesanan({
    required this.daftarItem,
    this.diskonDipilih,
    this.sudahLunas = false,
    this.sudahDipending = false,
  });

  final List<ItemKeranjang> daftarItem;
  final Diskon? diskonDipilih;
  final bool sudahLunas;
  final bool sudahDipending;
}

/// Halaman Detail Pesanan layar penuh (tanpa Bottom Navbar, tombol Back di kiri atas).
/// Mendukung ubah jumlah, Pilih Diskon, Tunda/Pending, Bayar Tunai (Offline), QRIS Statis (Offline),
/// serta Mirror 2 Device via Supabase Realtime.
class HalamanDetailPesanan extends StatefulWidget {
  const HalamanDetailPesanan({
    super.key,
    required this.brand,
    required this.cabang,
    required this.ownerId,
    required this.namaKasir,
    required this.peranKasir,
    this.shiftId,
    required this.daftarItemAwal,
    this.diskonAwal,
  });

  final Brand brand;
  final Cabang cabang;
  final String ownerId;
  final String namaKasir;
  final String peranKasir;
  final String? shiftId;
  final List<ItemKeranjang> daftarItemAwal;
  final Diskon? diskonAwal;

  @override
  State<HalamanDetailPesanan> createState() => _HalamanDetailPesananState();
}

class _HalamanDetailPesananState extends State<HalamanDetailPesanan> {
  late List<ItemKeranjang> _items;
  Diskon? _diskonDipilih;
  List<Diskon> _daftarDiskonAktif = [];
  PengaturanBayar? _pengaturanBayar;
  PengaturanStruk? _pengaturanStruk;
  String _metodeBayar = 'tunai';
  String _tipePesanan = 'makan_di_tempat'; // 'makan_di_tempat' | 'bawa_pulang'
  bool _memuat = true;
  bool _sedangBayar = false;

  int get _subtotal => _items.fold(0, (s, item) => s + item.subtotal);
  int get _potongan => _diskonDipilih?.hitungPotongan(_subtotal) ?? 0;
  int get _totalBayar => (_subtotal - _potongan).clamp(0, _subtotal);

  /// QRIS Statis: murni lokal, tidak butuh koneksi internet.
  bool get _bisaQris => _pengaturanBayar?.qrisSiapPakai ?? false;

  @override
  void initState() {
    super.initState();
    _items = List<ItemKeranjang>.from(widget.daftarItemAwal);
    _diskonDipilih = widget.diskonAwal;
    _muatKonfigurasi();
  }

  Future<void> _muatKonfigurasi() async {
    final diskons = await LayananToko.instansi.ambilDiskonAktifCabang(
      brandId: widget.brand.id,
      cabangId: widget.cabang.id,
    );
    final bayar = await LayananToko.instansi.ambilAtauBuatPengaturanBayar(
      cabangId: widget.cabang.id,
      ownerId: widget.ownerId,
    );
    final struk = await LayananToko.instansi.ambilAtauBuatPengaturanStruk(
      cabangId: widget.cabang.id,
      ownerId: widget.ownerId,
    );

    if (!mounted) return;
    setState(() {
      _daftarDiskonAktif = diskons;
      _pengaturanBayar = bayar;
      _pengaturanStruk = struk;
      _metodeBayar = bayar.tunaiAktif
          ? 'tunai'
          : (bayar.qrisSiapPakai ? 'qris' : 'tunai');
      _memuat = false;
    });
    _kirimMirrorDetail();
  }

  void _kirimMirrorDetail() {
    LayananMirror.instansi.kirimStatus(
      cabangId: widget.cabang.id,
      data: DataMirrorPelanggan(
        tahap: 'detail_pesanan',
        namaBrand: widget.brand.nama,
        namaCabang: widget.cabang.nama,
        daftarItem: _items,
        subtotal: _subtotal,
        namaDiskon: _diskonDipilih?.nama,
        potonganDiskon: _potongan,
        totalBayar: _totalBayar,
      ),
    );
  }

  void _kembaliKeStandbyDanKeluar({
    bool lunas = false,
    bool pending = false,
  }) {
    if (!lunas) {
      LayananMirror.instansi.kirimStatus(
        cabangId: widget.cabang.id,
        data: DataMirrorPelanggan(
          tahap: 'standby',
          namaBrand: widget.brand.nama,
          namaCabang: widget.cabang.nama,
        ),
      );
    }
    Navigator.of(context).pop(
      HasilDetailPesanan(
        daftarItem: _items,
        diskonDipilih: _diskonDipilih,
        sudahLunas: lunas,
        sudahDipending: pending,
      ),
    );
  }

  Future<void> _ubahJumlah(int indeks, int delta) async {
    if (indeks < 0 || indeks >= _items.length) return;

    // Validasi: saat jumlah 1 dan klik minus (-), tampilkan konfirmasi hapus produk.
    if (delta < 0 && _items[indeks].jumlah <= 1) {
      final namaProduk = _items[indeks].namaProduk;
      final yakin = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Hapus Produk?'),
          content: Text(
            'Apakah Anda yakin ingin menghapus "$namaProduk" dari keranjang?',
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
              child: const Text('Hapus'),
            ),
          ],
        ),
      );
      if (yakin != true || !mounted) return;
    }

    setState(() {
      if (indeks >= _items.length) return;
      final baru = _items[indeks].jumlah + delta;
      if (baru <= 0) {
        _items.removeAt(indeks);
      } else {
        _items[indeks] = _items[indeks].salinDengan(jumlah: baru);
      }
      if (_diskonDipilih != null && _subtotal < _diskonDipilih!.minimalBelanja) {
        _diskonDipilih = null;
      }
    });
    _kirimMirrorDetail();
  }

  Future<void> _pilihDiskon() async {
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
              const Text(
                'Pilih Diskon Aktif',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              if (_daftarDiskonAktif.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Text(
                    'Belum ada promo diskon aktif untuk cabang ini. Owner dapat membuatnya di menu Kelola Diskon.',
                    textAlign: TextAlign.center,
                  ),
                )
              else ...[
                if (_diskonDipilih != null)
                  ListTile(
                    leading: const Icon(Icons.close_rounded),
                    title: const Text('Hapus Diskon'),
                    onTap: () {
                      setState(() => _diskonDipilih = null);
                      _kirimMirrorDetail();
                      Navigator.pop(ctx);
                    },
                  ),
                for (final d in _daftarDiskonAktif) ...[
                  Builder(
                    builder: (_) {
                      final memenuhi = _subtotal >= d.minimalBelanja;
                      final labelNilai = d.apakahPersen
                          ? '${d.nilai}%'
                          : UtilKeamanan.formatRupiah(d.nilai);
                      return ListTile(
                        enabled: memenuhi,
                        leading: Icon(
                          _diskonDipilih?.id == d.id
                              ? Icons.check_circle_rounded
                              : Icons.local_offer_outlined,
                          color: memenuhi ? TemaAplikasi.biruUtama : Colors.grey,
                        ),
                        title: Text(
                          '${d.nama} ($labelNilai)',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          [
                            if (d.apakahPersen && d.maksimalPotongan > 0)
                              'Maks. ${UtilKeamanan.formatRupiah(d.maksimalPotongan)}',
                            if (d.minimalBelanja > 0)
                              'Min. belanja ${UtilKeamanan.formatRupiah(d.minimalBelanja)}'
                            else
                              'Tanpa minimal belanja',
                          ].join(' • '),
                        ),
                        onTap: memenuhi
                            ? () {
                                setState(() => _diskonDipilih = d);
                                _kirimMirrorDetail();
                                Navigator.pop(ctx);
                              }
                            : null,
                      );
                    },
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _tundaPending() async {
    if (_items.isEmpty) return;
    final ctrlLabel = TextEditingController();
    final label = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tunda / Pending Pesanan'),
        content: TextField(
          controller: ctrlLabel,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Label Pesanan (Opsional)',
            hintText: 'Misal: Meja 2 atau Bapak baju biru',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrlLabel.text.trim()),
            child: const Text('Simpan Pending'),
          ),
        ],
      ),
    );

    if (label == null) return;
    await LayananKasir.instansi.simpanPending(
      cabangId: widget.cabang.id,
      label: label,
      items: _items,
      diskonId: _diskonDipilih?.id,
    );
    if (!mounted) return;
    _kembaliKeStandbyDanKeluar(pending: true);
  }

  Future<void> _mulaiPembayaran() async {
    if (_items.isEmpty || _sedangBayar) return;
    if (_metodeBayar == 'qris') {
      await _sheetBayarQris();
    } else {
      await _sheetBayarTunai();
    }
  }

  Future<void> _sheetBayarTunai() async {
    final ctrlUang = TextEditingController(
      text: UtilKeamanan.formatRibuan(_totalBayar),
    );
    int uangDiterima = _totalBayar;

    final konfirmasiUang = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) {
          final kembalian = uangDiterima - _totalBayar;
          final cukup = uangDiterima >= _totalBayar;

          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                4,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Pembayaran Tunai',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Total Tagihan: ${UtilKeamanan.formatRupiah(_totalBayar)}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: TemaAplikasi.biruUtama,
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: ctrlUang,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FormatterRupiah()],
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Uang Diterima',
                      prefixText: 'Rp ',
                    ),
                    onChanged: (v) {
                      setModal(() {
                        uangDiterima = UtilKeamanan.parseRupiah(v);
                      });
                    },
                  ),
                  const SizedBox(height: 12),
                  // Tombol nominal cepat
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _chipNominal('Uang Pas', _totalBayar, (n) {
                        ctrlUang.text = UtilKeamanan.formatRibuan(n);
                        setModal(() => uangDiterima = n);
                      }),
                      _chipNominal('Rp 50.000', 50000, (n) {
                        ctrlUang.text = UtilKeamanan.formatRibuan(n);
                        setModal(() => uangDiterima = n);
                      }),
                      _chipNominal('Rp 100.000', 100000, (n) {
                        ctrlUang.text = UtilKeamanan.formatRibuan(n);
                        setModal(() => uangDiterima = n);
                      }),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: cukup
                          ? TemaAplikasi.biruMuda
                          : TemaAplikasi.merahBahaya.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          cukup ? 'Kembalian' : 'Uang Kurang',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: cukup
                                ? TemaAplikasi.biruTua
                                : TemaAplikasi.merahBahaya,
                          ),
                        ),
                        Text(
                          UtilKeamanan.formatRupiah(kembalian.abs()),
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: cukup
                                ? TemaAplikasi.biruTua
                                : TemaAplikasi.merahBahaya,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed:
                        cukup ? () => Navigator.pop(ctx, uangDiterima) : null,
                    child: const Text('Selesaikan Pembayaran'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    if (konfirmasiUang == null) return;
    await _simpanTransaksiDanBukaSukses(
      metodeBayar: 'tunai',
      uangDiterima: konfirmasiUang,
    );
  }

  Widget _chipNominal(
    String label,
    int nominal,
    ValueChanged<int> saatPilih,
  ) {
    return ActionChip(
      label: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
      onPressed: () => saatPilih(nominal),
    );
  }

  Future<void> _sheetBayarQris() async {
    final bayar = _pengaturanBayar;
    if (bayar == null || !bayar.qrisSiapPakai) {
      NotifikasiPopup.tampilkan(
        context,
        'Cabang belum mengatur QRIS Merchant. Atur lewat menu Pembayaran (Owner).',
        tipe: TipePopup.peringatan,
      );
      return;
    }

    // QRIS Statis: QR merchant asli yang ditampilkan apa adanya (bisa offline).
    final qrisStatis = bayar.qrisStatisPayload.trim();

    // Kirim QRIS ke Layar Pelanggan secara real-time.
    LayananMirror.instansi.kirimStatus(
      cabangId: widget.cabang.id,
      data: DataMirrorPelanggan(
        tahap: 'qris',
        namaBrand: widget.brand.nama,
        namaCabang: widget.cabang.nama,
        totalBayar: _totalBayar,
        qrisStatis: qrisStatis,
        namaMerchantQris: bayar.namaMerchantQris,
      ),
    );

    final lunas = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: const BoxDecoration(
                      color: TemaAplikasi.biruMuda,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.qr_code_2_rounded,
                      size: 22,
                      color: TemaAplikasi.biruUtama,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'Scan QRIS Merchant',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                bayar.namaMerchantQris,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: TemaAplikasi.biruUtama,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                UtilKeamanan.formatRupiah(_totalBayar),
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                  color: TemaAplikasi.biruTua,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Minta pelanggan memasukkan nominal di atas',
                style: TextStyle(
                  fontSize: 12.5,
                  color: Theme.of(ctx).brightness == Brightness.dark
                      ? TemaAplikasi.teksSekunderGelap
                      : TemaAplikasi.teksSekunderTerang,
                ),
              ),
              const SizedBox(height: 16),
              Center(
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: TemaAplikasi.garisTerang,
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: TemaAplikasi.biruUtama.withValues(alpha: 0.10),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: TampilanQris(
                    data: qrisStatis,
                    size: 230,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: TemaAplikasi.oranyePeringatan.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: TemaAplikasi.oranyePeringatan.withValues(
                      alpha: 0.35,
                    ),
                  ),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 18,
                      color: TemaAplikasi.oranyePeringatan,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'QR ini QRIS Statis: nominal diinput pelanggan di aplikasi pembayaran. Pastikan uang masuk (cek soundbox / aplikasi merchant) sebelum menekan Konfirmasi Lunas.',
                        style: TextStyle(fontSize: 12.5, height: 1.45),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => Navigator.pop(ctx, true),
                  icon: const Icon(Icons.verified_rounded),
                  label: const Text('Konfirmasi Lunas'),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (lunas == true) {
      await _simpanTransaksiDanBukaSukses(
        metodeBayar: 'qris',
        uangDiterima: _totalBayar,
      );
    } else {
      _kirimMirrorDetail();
    }
  }

  Future<void> _simpanTransaksiDanBukaSukses({
    required String metodeBayar,
    required int uangDiterima,
  }) async {
    setState(() => _sedangBayar = true);

    final trx = await LayananKasir.instansi.selesaikanTransaksi(
      brandId: widget.brand.id,
      cabangId: widget.cabang.id,
      ownerId: widget.ownerId,
      shiftId: widget.shiftId,
      namaKasir: widget.namaKasir,
      peranKasir: widget.peranKasir,
      daftarItem: _items,
      diskonDipilih: _diskonDipilih,
      metodeBayar: metodeBayar,
      uangDiterima: uangDiterima,
    );

    if (!mounted) return;
    setState(() => _sedangBayar = false);

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => HalamanBayarSukses(
          transaksi: trx,
          brand: widget.brand,
          cabang: widget.cabang,
          pengaturanStruk: _pengaturanStruk ??
              PengaturanStruk.bawaan(
                cabangId: widget.cabang.id,
                ownerId: widget.ownerId,
              ),
        ),
      ),
    );

    if (!mounted) return;
    _kembaliKeStandbyDanKeluar(lunas: true);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _kembaliKeStandbyDanKeluar();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Detail Pesanan'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: _kembaliKeStandbyDanKeluar,
          ),
        ),
        body: _memuat
            ? const Center(child: CircularProgressIndicator())
            : _items.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'Keranjang pesanan kosong.',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton(
                            onPressed: _kembaliKeStandbyDanKeluar,
                            child: const Text('Kembali ke Kasir'),
                          ),
                        ],
                      ),
                    ),
                  )
                : Column(
                    children: [
                      Expanded(
                        child: ListView(
                          padding: const EdgeInsets.all(16),
                          children: [
                            // CARD 1: Pilihan Makan di Tempat / Bawa Pulang
                            KartuKontainer(
                              padding: const EdgeInsets.all(6),
                              anak: LayoutBuilder(
                                builder: (context, batas) {
                                  final temaGelap =
                                      Theme.of(context).brightness ==
                                          Brightness.dark;
                                  final warnaGaris = temaGelap
                                      ? TemaAplikasi.garisGelap
                                      : TemaAplikasi.garisTerang;
                                  final setengah = batas.maxWidth / 2;
                                  final makanDiTempat =
                                      _tipePesanan == 'makan_di_tempat';
                                  return SizedBox(
                                    height: 44,
                                    child: RepaintBoundary(
                                      child: Stack(
                                        children: [
                                          AnimatedPositioned(
                                            left:
                                                makanDiTempat ? 0 : setengah,
                                            top: 0,
                                            bottom: 0,
                                            width: setengah,
                                            duration: const Duration(
                                              milliseconds: 260,
                                            ),
                                            curve: Curves.fastOutSlowIn,
                                            child: Container(
                                              decoration: BoxDecoration(
                                                color: TemaAplikasi.biruUtama,
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                                border: Border.all(
                                                  color: warnaGaris,
                                                  width: 1.4,
                                                ),
                                              ),
                                            ),
                                          ),
                                          Row(
                                            children: [
                                              Expanded(
                                                child: GestureDetector(
                                                  behavior:
                                                      HitTestBehavior.opaque,
                                                  onTap: () => setState(
                                                    () => _tipePesanan =
                                                        'makan_di_tempat',
                                                  ),
                                                  child: Center(
                                                    child: Row(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        Icon(
                                                          Icons
                                                              .restaurant_rounded,
                                                          size: 17,
                                                          color: makanDiTempat
                                                              ? Colors.white
                                                              : (temaGelap
                                                                  ? TemaAplikasi
                                                                      .teksSekunderGelap
                                                                  : TemaAplikasi
                                                                      .teksSekunderTerang),
                                                        ),
                                                        const SizedBox(
                                                          width: 6,
                                                        ),
                                                        Text(
                                                          'Makan di Tempat',
                                                          style: TextStyle(
                                                            fontSize: 12.5,
                                                            fontWeight:
                                                                makanDiTempat
                                                                    ? FontWeight
                                                                        .w800
                                                                    : FontWeight
                                                                        .w600,
                                                            color: makanDiTempat
                                                                ? Colors.white
                                                                : (temaGelap
                                                                    ? TemaAplikasi
                                                                        .teksSekunderGelap
                                                                    : TemaAplikasi
                                                                        .teksSekunderTerang),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              Expanded(
                                                child: GestureDetector(
                                                  behavior:
                                                      HitTestBehavior.opaque,
                                                  onTap: () => setState(
                                                    () => _tipePesanan =
                                                        'bawa_pulang',
                                                  ),
                                                  child: Center(
                                                    child: Row(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        Icon(
                                                          Icons
                                                              .takeout_dining_outlined,
                                                          size: 17,
                                                          color: !makanDiTempat
                                                              ? Colors.white
                                                              : (temaGelap
                                                                  ? TemaAplikasi
                                                                      .teksSekunderGelap
                                                                  : TemaAplikasi
                                                                      .teksSekunderTerang),
                                                        ),
                                                        const SizedBox(
                                                          width: 6,
                                                        ),
                                                        Text(
                                                          'Bawa Pulang',
                                                          style: TextStyle(
                                                            fontSize: 12.5,
                                                            fontWeight:
                                                                !makanDiTempat
                                                                    ? FontWeight
                                                                        .w800
                                                                    : FontWeight
                                                                        .w600,
                                                            color:
                                                                !makanDiTempat
                                                                    ? Colors
                                                                        .white
                                                                    : (temaGelap
                                                                        ? TemaAplikasi
                                                                            .teksSekunderGelap
                                                                        : TemaAplikasi
                                                                            .teksSekunderTerang),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),

                            const SizedBox(height: 14),

                            // CARD 2 (TERPADU): Daftar Pesanan + Diskon + Total Bayar di bawah
                            KartuKontainer(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              anak: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  const Padding(
                                    padding: EdgeInsets.fromLTRB(16, 4, 16, 8),
                                    child: Text(
                                      'Rincian Pesanan',
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  for (int i = 0; i < _items.length; i++) ...[
                                    if (i > 0)
                                      const Divider(
                                        height: 1,
                                        indent: 16,
                                        endIndent: 16,
                                      ),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                        vertical: 10,
                                      ),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  _items[i].namaProduk,
                                                  maxLines: 2,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w700,
                                                    fontSize: 14.5,
                                                  ),
                                                ),
                                                if (_items[i]
                                                    .varianTerpilih
                                                    .isNotEmpty)
                                                  Text(
                                                    _items[i].ringkasanVarian,
                                                    maxLines: 2,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontSize: 12,
                                                      color: TemaAplikasi
                                                          .teksSekunderTerang,
                                                    ),
                                                  ),
                                                const SizedBox(height: 3),
                                                Text(
                                                  '${UtilKeamanan.formatRupiah(_items[i].hargaPerItem)}  •  Subtotal ${UtilKeamanan.formatRupiah(_items[i].subtotal)}',
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w700,
                                                    color:
                                                        TemaAplikasi.biruUtama,
                                                    fontSize: 12.5,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              IconButton(
                                                visualDensity:
                                                    VisualDensity.compact,
                                                onPressed: () =>
                                                    _ubahJumlah(i, -1),
                                                icon: const Icon(
                                                  Icons
                                                      .remove_circle_outline_rounded,
                                                  size: 22,
                                                ),
                                              ),
                                              Text(
                                                '${_items[i].jumlah}',
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 15,
                                                ),
                                              ),
                                              IconButton(
                                                visualDensity:
                                                    VisualDensity.compact,
                                                onPressed: () =>
                                                    _ubahJumlah(i, 1),
                                                icon: const Icon(
                                                  Icons
                                                      .add_circle_outline_rounded,
                                                  color: TemaAplikasi.biruUtama,
                                                  size: 22,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],

                                  // Diskon di antara Rincian Pesanan dan Total Bayar (masih 1 card)
                                  const Divider(height: 20),
                                  InkWell(
                                    onTap: _pilihDiskon,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                        vertical: 8,
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(
                                            Icons.local_offer_outlined,
                                            color: TemaAplikasi.biruUtama,
                                            size: 20,
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  _diskonDipilih == null
                                                      ? 'Pilih Diskon'
                                                      : 'Diskon: ${_diskonDipilih!.nama}',
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w700,
                                                    fontSize: 14,
                                                  ),
                                                ),
                                                Text(
                                                  _diskonDipilih == null
                                                      ? 'Ketuk untuk memakai promo aktif'
                                                      : 'Potongan -${UtilKeamanan.formatRupiah(_potongan)}',
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    color: TemaAplikasi
                                                        .hijauSukses,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const Icon(
                                            Icons.chevron_right_rounded,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),

                                  // Total Bayar selalu di paling bawah Card 2
                                  const Divider(height: 20),
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      16,
                                      2,
                                      16,
                                      6,
                                    ),
                                    child: Column(
                                      children: [
                                        _barisRingkasan(
                                          'Subtotal',
                                          UtilKeamanan.formatRupiah(_subtotal),
                                        ),
                                        if (_potongan > 0) ...[
                                          const SizedBox(height: 6),
                                          _barisRingkasan(
                                            'Diskon (${_diskonDipilih?.nama ?? ""})',
                                            '-${UtilKeamanan.formatRupiah(_potongan)}',
                                            warnaNilai:
                                                TemaAplikasi.hijauSukses,
                                          ),
                                        ],
                                        const SizedBox(height: 10),
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            const Text(
                                              'Total Bayar',
                                              style: TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.w900,
                                              ),
                                            ),
                                            Text(
                                              UtilKeamanan.formatRupiah(
                                                _totalBayar,
                                              ),
                                              style: const TextStyle(
                                                fontSize: 20,
                                                fontWeight: FontWeight.w900,
                                                color: TemaAplikasi.biruUtama,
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

                            // CARD 3: Metode Pembayaran (Tunai & QRIS tanpa "Bisa Offline")
                            KartuKontainer(
                              anak: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Metode Pembayaran',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      if (_pengaturanBayar?.tunaiAktif ??
                                          true) ...[
                                        Expanded(
                                          child: _TombolMetode(
                                            ikon: Icons.payments_outlined,
                                            label: 'Tunai',
                                            terpilih: _metodeBayar == 'tunai',
                                            aktif: true,
                                            saatDitekan: () => setState(
                                              () => _metodeBayar = 'tunai',
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                      ],
                                      Expanded(
                                        child: _TombolMetode(
                                          ikon: Icons.qr_code_2_rounded,
                                          label: 'QRIS',
                                          sublabel:
                                              _bisaQris ? null : 'Belum Diatur',
                                          terpilih: _metodeBayar == 'qris',
                                          aktif: _bisaQris,
                                          saatDitekan: _bisaQris
                                              ? () => setState(
                                                    () => _metodeBayar = 'qris',
                                                  )
                                              : null,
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

                      // Tombol Bawah: Kiri = Pending (persegi panjang kecil), Kanan = Bayar (lebih panjang)
                      SafeArea(
                        top: false,
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                          decoration: BoxDecoration(
                            color:
                                Theme.of(context).brightness == Brightness.dark
                                    ? TemaAplikasi.permukaanGelap
                                    : TemaAplikasi.permukaanTerang,
                            border: Border(
                              top: BorderSide(
                                color: Theme.of(context).brightness ==
                                        Brightness.dark
                                    ? TemaAplikasi.garisGelap
                                    : TemaAplikasi.garisTerang,
                                width: 1.8,
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              SizedBox(
                                height: 52,
                                child: OutlinedButton.icon(
                                  onPressed:
                                      _sedangBayar ? null : _tundaPending,
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(112, 52),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                    ),
                                  ),
                                  icon: const Icon(
                                    Icons.pause_circle_outline_rounded,
                                    size: 19,
                                  ),
                                  label: const Text('Pending'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: ElevatedButton.icon(
                                  onPressed:
                                      _sedangBayar ? null : _mulaiPembayaran,
                                  icon: Icon(
                                    _metodeBayar == 'qris'
                                        ? Icons.qr_code_2_rounded
                                        : Icons.payments_rounded,
                                  ),
                                  label: Text(
                                    'Bayar ${UtilKeamanan.formatRupiah(_totalBayar)}',
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
      ),
    );
  }

  Widget _barisRingkasan(String label, String nilai, {Color? warnaNilai}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 14),
          ),
        ),
        const SizedBox(width: 12),
        Text(
          nilai,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: warnaNilai,
          ),
        ),
      ],
    );
  }
}

class _TombolMetode extends StatelessWidget {
  const _TombolMetode({
    required this.ikon,
    required this.label,
    this.sublabel,
    required this.terpilih,
    required this.aktif,
    this.saatDitekan,
  });

  final IconData ikon;
  final String label;
  final String? sublabel;
  final bool terpilih;
  final bool aktif;
  final VoidCallback? saatDitekan;

  @override
  Widget build(BuildContext context) {
    final temaGelap = Theme.of(context).brightness == Brightness.dark;
    final warnaAksen =
        temaGelap ? const Color(0xFF60A5FA) : TemaAplikasi.biruUtama;
    final warnaTeks = temaGelap
        ? TemaAplikasi.teksUtamaGelap
        : TemaAplikasi.teksUtamaTerang;
    final warnaGaris =
        temaGelap ? TemaAplikasi.garisGelap : TemaAplikasi.garisTerang;
    final warna = !aktif ? Colors.grey : (terpilih ? warnaAksen : warnaTeks);

    return InkWell(
      onTap: saatDitekan,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(
          color: terpilih
              ? (temaGelap ? const Color(0xFF1E3A5F) : TemaAplikasi.biruMuda)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: terpilih ? warnaAksen : warnaGaris,
            width: terpilih ? 2 : 1.4,
          ),
        ),
        child: Column(
          children: [
            Icon(ikon, color: warna, size: 26),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontWeight: FontWeight.w800, color: warna),
            ),
            if (sublabel != null && sublabel!.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                sublabel!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  color: aktif
                      ? (temaGelap
                          ? TemaAplikasi.teksSekunderGelap
                          : TemaAplikasi.teksSekunderTerang)
                      : Colors.grey,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
