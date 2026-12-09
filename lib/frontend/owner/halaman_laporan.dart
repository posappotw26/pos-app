import 'package:flutter/material.dart';

import '../../backend/layanan/layanan_kasir.dart';
import '../../backend/layanan/layanan_struk.dart';
import '../../backend/layanan/layanan_toko.dart';
import '../../backend/layanan/util_keamanan.dart';
import '../../backend/model/model_brand.dart';
import '../../backend/model/model_pengaturan.dart';
import '../../backend/model/model_transaksi.dart';
import '../../config/config_aplikasi.dart';
import '../../config/tema_aplikasi.dart';
import '../komponen/banner_konteks_toko.dart';
import '../komponen/dialog_pin_owner.dart';
import '../komponen/grafik_penjualan.dart';
import '../komponen/kartu_kontainer.dart';
import '../komponen/notifikasi_popup.dart';
import '../komponen/pratinjau_struk.dart';

/// Halaman Laporan Penjualan & Riwayat Transaksi.
/// - Mode Owner: filter Hari/Minggu/Bulan/Tahun + 1 Cabang / Semua Cabang, Grafik, Produk Terlaris, Cetak Ulang maks 7 hari, Void dilindungi PIN Owner.
/// - Mode Staff: khusus cabang sendiri, hanya daftar riwayat untuk Cetak Ulang (maks 7 hari) & Kirim Struk.
class HalamanLaporan extends StatefulWidget {
  const HalamanLaporan({
    super.key,
    required this.ownerId,
    required this.brand,
    required this.cabangAktif,
    this.modeStaffHanyaRiwayat = false,
    this.namaKasirFilter,
  });

  final String ownerId;
  final Brand brand;
  final Cabang cabangAktif;
  final bool modeStaffHanyaRiwayat;
  final String? namaKasirFilter;

  @override
  State<HalamanLaporan> createState() => _HalamanLaporanState();
}

class _HalamanLaporanState extends State<HalamanLaporan> {
  PeriodeLaporan _periode = PeriodeLaporan.hari;
  DateTime _tanggalAcuan = DateTime.now();
  bool _gabunganSemuaCabang = false;
  bool _online = true;
  bool _memuat = true;
  RingkasanLaporan? _laporan;
  PengaturanStruk? _struk;

  @override
  void initState() {
    super.initState();
    _muatLaporan();
  }

  /// Teks rentang tanggal periode terpilih (dipakai sebagai info di bawah chip).
  String _rentangPeriode() {
    final a = _tanggalAcuan;
    String dua(int v) => v.toString().padLeft(2, '0');
    switch (_periode) {
      case PeriodeLaporan.hari:
        return 'Periode: ${dua(a.day)}/${dua(a.month)}/${a.year} (1 hari)';
      case PeriodeLaporan.minggu:
        final awal = DateTime(a.year, a.month, a.day)
            .subtract(Duration(days: a.weekday - 1));
        final akhir = awal.add(const Duration(days: 6));
        return 'Periode: ${dua(awal.day)}/${dua(awal.month)} - '
            '${dua(akhir.day)}/${dua(akhir.month)}/${akhir.year} (7 hari)';
      case PeriodeLaporan.bulan:
        return 'Periode: ${dua(a.day)}/${dua(a.month)}/${a.year} (bulan ${dua(a.month)}/${a.year})';
      case PeriodeLaporan.tahun:
        return 'Periode: Tahun ${a.year} (12 bulan)';
    }
  }

  Future<void> _muatLaporan() async {
    setState(() => _memuat = true);
    final online = await UtilKeamanan.cekKoneksiInternet();
    final struk = await LayananToko.instansi.ambilAtauBuatPengaturanStruk(
      cabangId: widget.cabangAktif.id,
      ownerId: widget.ownerId,
    );
    final hasil = await LayananKasir.instansi.buatLaporan(
      brandId: widget.brand.id,
      cabangId: widget.modeStaffHanyaRiwayat
          ? widget.cabangAktif.id
          : (_gabunganSemuaCabang ? null : widget.cabangAktif.id),
      periode: widget.modeStaffHanyaRiwayat ? PeriodeLaporan.minggu : _periode,
      tanggalAcuan: _tanggalAcuan,
      filterNamaKasir:
          widget.modeStaffHanyaRiwayat ? widget.namaKasirFilter : null,
      batasHariTerakhir: widget.modeStaffHanyaRiwayat ? 7 : null,
    );

    if (!mounted) return;
    setState(() {
      _online = online;
      _struk = struk;
      _laporan = hasil;
      _memuat = false;
    });
  }

  Future<void> _pilihTanggal() async {
    final dipilih = await showDatePicker(
      context: context,
      initialDate: _tanggalAcuan,
      firstDate: DateTime(2024),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (dipilih != null) {
      setState(() => _tanggalAcuan = dipilih);
      await _muatLaporan();
    }
  }

  Future<void> _bukaDetailTransaksi(Transaksi trx) async {
    final pengaturanStruk = _struk ??
        PengaturanStruk.bawaan(
          cabangId: widget.cabangAktif.id,
          ownerId: widget.ownerId,
        );
    final kunciStruk = GlobalKey();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Detail Struk • ${trx.nomorStruk}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              PratinjauStruk(
                pengaturan: pengaturanStruk,
                namaBrand: widget.brand.nama,
                cabang: widget.cabangAktif,
                transaksi: trx,
                kunciEkspor: kunciStruk,
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: trx.bisaCetakUlang
                          ? () async {
                              final hasil = await LayananStruk.instansi
                                  .cetakStrukTransaksi(
                                transaksi: trx,
                                pengaturan: pengaturanStruk,
                                namaBrand: widget.brand.nama,
                                cabang: widget.cabangAktif,
                              );
                              if (!ctx.mounted) return;
                              NotifikasiPopup.tampilkan(ctx, hasil.pesan);
                            }
                          : null,
                      icon: const Icon(Icons.print_outlined, size: 18),
                      label: Text(
                        trx.bisaCetakUlang ? 'Cetak Ulang' : 'Lewat 7 Hari',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final hasil = await LayananStruk.instansi
                            .bagikanStrukGambar(
                          kunciRepaint: kunciStruk,
                          nomorStruk: trx.nomorStruk,
                          namaBrand: widget.brand.nama,
                        );
                        if (!ctx.mounted) return;
                        NotifikasiPopup.tampilkan(ctx, hasil.pesan);
                      },
                      icon: const Icon(Icons.share_outlined, size: 18),
                      label: const Text('Kirim Struk'),
                    ),
                  ),
                ],
              ),
              if (!widget.modeStaffHanyaRiwayat && !trx.apakahVoid) ...[
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    Navigator.pop(ctx);
                    await _prosesVoid(trx);
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: TemaAplikasi.merahBahaya,
                    side: const BorderSide(color: TemaAplikasi.merahBahaya),
                  ),
                  icon: const Icon(Icons.cancel_outlined),
                  label: const Text('Batalkan Transaksi (Void)'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _prosesVoid(Transaksi trx) async {
    final ctrlAlasan = TextEditingController();
    final alasan = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Batalkan ${trx.nomorStruk}?'),
        content: TextField(
          controller: ctrlAlasan,
          decoration: const InputDecoration(
            labelText: 'Alasan Pembatalan (Opsional)',
            hintText: 'Misal: Salah input pesanan',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: TemaAplikasi.merahBahaya,
            ),
            onPressed: () => Navigator.pop(ctx, ctrlAlasan.text.trim()),
            child: const Text('Lanjut PIN Owner'),
          ),
        ],
      ),
    );
    if (alasan == null || !mounted) return;

    final pinValid = await tampilkanDialogPinOwner(
      context,
      judul: 'Otorisasi Void Transaksi',
      deskripsi:
          'Masukkan PIN Owner ${ConfigAplikasi.panjangPinOwner} digit untuk membatalkan transaksi ${trx.nomorStruk}.',
    );
    if (!pinValid || !mounted) return;

    await LayananKasir.instansi.voidTransaksi(transaksi: trx, alasan: alasan);
    if (!mounted) return;
    NotifikasiPopup.tampilkan(
      context,
      'Transaksi ${trx.nomorStruk} berhasil dibatalkan (Void).',
      tipe: TipePopup.peringatan,
    );
    await _muatLaporan();
  }

  @override
  Widget build(BuildContext context) {
    final lap = _laporan;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.modeStaffHanyaRiwayat
              ? 'Riwayat Transaksi'
              : 'Laporan Penjualan',
        ),
        actions: [
          if (!widget.modeStaffHanyaRiwayat)
            IconButton(
              onPressed: _pilihTanggal,
              tooltip: 'Pilih Tanggal',
              icon: const Icon(Icons.calendar_today_rounded),
            ),
        ],
      ),
      body: _memuat || lap == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _muatLaporan,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
              children: [
                BannerKonteksToko(
                  namaBrand: widget.brand.nama,
                  namaCabang: (!widget.modeStaffHanyaRiwayat &&
                          _gabunganSemuaCabang)
                      ? 'Semua Cabang'
                      : widget.cabangAktif.nama,
                ),
                if (!_online)
                  Container(
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: TemaAplikasi.oranyePeringatan
                          .withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'Mode Offline: Menampilkan data transaksi lokal di perangkat ini. Hubungkan ke internet untuk memuat transaksi terbaru dari cabang lain.',
                      style: TextStyle(fontSize: 12.5),
                    ),
                  ),

                if (widget.modeStaffHanyaRiwayat) ...[
                  KartuKontainer(
                    warnaLatar: TemaAplikasi.biruUtama,
                    padding: const EdgeInsets.all(16),
                    anak: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Transaksi Saya (${widget.namaKasirFilter ?? 'Kasir'}) • 7 Hari Terakhir',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.9),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  UtilKeamanan.formatRupiah(lap.totalOmzet),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 22,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                '${lap.jumlahTransaksi} Transaksi',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ],

                if (!widget.modeStaffHanyaRiwayat) ...[
                  // Filter Periode 4 Kolom Simetris Clean Neo-Brutalist
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: TemaAplikasi.dekorasiBrutal(
                      temaGelap:
                          Theme.of(context).brightness == Brightness.dark,
                      radius: 12,
                      tebalGaris: 1.8,
                      offsetBayangan: 3,
                    ),
                    child: Row(
                      children: [
                        for (final entry in const [
                          (nilai: PeriodeLaporan.hari, label: 'Harian'),
                          (nilai: PeriodeLaporan.minggu, label: 'Mingguan'),
                          (nilai: PeriodeLaporan.bulan, label: 'Bulanan'),
                          (nilai: PeriodeLaporan.tahun, label: 'Tahunan'),
                        ])
                          Expanded(
                            child: GestureDetector(
                              onTap: () {
                                if (_periode == entry.nilai) return;
                                setState(() => _periode = entry.nilai);
                                _muatLaporan();
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                  horizontal: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: _periode == entry.nilai
                                      ? TemaAplikasi.biruUtama
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Center(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      entry.label,
                                      maxLines: 1,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: _periode == entry.nilai
                                            ? FontWeight.w800
                                            : FontWeight.w600,
                                        color: _periode == entry.nilai
                                            ? Colors.white
                                            : (Theme.of(context).brightness ==
                                                    Brightness.dark
                                                ? TemaAplikasi.teksSekunderGelap
                                                : TemaAplikasi
                                                    .teksSekunderTerang),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _rentangPeriode(),
                    style: TextStyle(
                      fontSize: 12.5,
                      color: Theme.of(context).brightness == Brightness.dark
                          ? TemaAplikasi.teksSekunderGelap
                          : TemaAplikasi.teksSekunderTerang,
                    ),
                  ),
                  const SizedBox(height: 10),
                  // Filter Cabang vs Semua Cabang — 2 kolom simetris sejajar & rapi
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: TemaAplikasi.dekorasiBrutal(
                      temaGelap:
                          Theme.of(context).brightness == Brightness.dark,
                      radius: 12,
                      tebalGaris: 1,
                      offsetBayangan: 3,
                    ),
                    child: Row(
                      children: [
                        for (final opsi in [
                          (
                            semua: false,
                            ikon: Icons.storefront_outlined,
                            label: widget.cabangAktif.nama,
                          ),
                          (
                            semua: true,
                            ikon: Icons.hub_outlined,
                            label: 'Semua Cabang',
                          ),
                        ])
                          Expanded(
                            child: GestureDetector(
                              onTap: () {
                                if (_gabunganSemuaCabang == opsi.semua) return;
                                setState(
                                  () => _gabunganSemuaCabang = opsi.semua,
                                );
                                _muatLaporan();
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                curve: Curves.easeOutCubic,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                  horizontal: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: _gabunganSemuaCabang == opsi.semua
                                      ? TemaAplikasi.biruUtama
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(9),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      opsi.ikon,
                                      size: 16,
                                      color: _gabunganSemuaCabang == opsi.semua
                                          ? Colors.white
                                          : (Theme.of(context).brightness ==
                                                  Brightness.dark
                                              ? TemaAplikasi.teksSekunderGelap
                                              : TemaAplikasi
                                                  .teksSekunderTerang),
                                    ),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        opsi.label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight:
                                              _gabunganSemuaCabang == opsi.semua
                                                  ? FontWeight.w800
                                                  : FontWeight.w600,
                                          color:
                                              _gabunganSemuaCabang == opsi.semua
                                                  ? Colors.white
                                                  : (Theme.of(context)
                                                              .brightness ==
                                                          Brightness.dark
                                                      ? TemaAplikasi
                                                          .teksSekunderGelap
                                                      : TemaAplikasi
                                                          .teksSekunderTerang),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Kartu Ringkasan Omset
                  KartuKontainer(
                    warnaLatar: TemaAplikasi.biruUtama,
                    anak: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Total Omset • ${_rentangPeriode().replaceFirst('Periode: ', '')}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.9),
                            fontSize: 12.5,
                          ),
                        ),
                        const SizedBox(height: 6),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            UtilKeamanan.formatRupiah(lap.totalOmzet),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 26,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Transaksi',
                                      style: TextStyle(
                                        color:
                                            Colors.white.withValues(alpha: 0.8),
                                        fontSize: 11,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${lap.jumlahTransaksi}',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Expanded(
                                flex: 2,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Tunai',
                                      style: TextStyle(
                                        color:
                                            Colors.white.withValues(alpha: 0.8),
                                        fontSize: 11,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: Text(
                                        UtilKeamanan.formatRupiah(
                                          lap.omzetTunai,
                                        ),
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Expanded(
                                flex: 2,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      'QRIS',
                                      style: TextStyle(
                                        color:
                                            Colors.white.withValues(alpha: 0.8),
                                        fontSize: 11,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerRight,
                                      child: Text(
                                        UtilKeamanan.formatRupiah(
                                          lap.omzetQris,
                                        ),
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // Grafik Tren Penjualan
                  KartuKontainer(
                    anak: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Grafik Tren Penjualan',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 12),
                        GrafikPenjualan(
                          titikGrafik: lap.titikGrafik,
                          periode: _periode,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // Produk Terlaris
                  if (lap.produkTerlaris.isNotEmpty) ...[
                    KartuKontainer(
                      anak: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Produk Terlaris',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 8),
                          for (final p in lap.produkTerlaris)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      p.namaProduk,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    '${p.jumlahTerjual}x • ${UtilKeamanan.formatRupiah(p.totalOmzet)}',
                                    style: const TextStyle(
                                      color: TemaAplikasi.biruUtama,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                ],

                // Riwayat Transaksi
                Text(
                  'Riwayat Transaksi (${lap.daftarTransaksi.length})',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                if (lap.daftarTransaksi.isEmpty)
                  const KartuKontainer(
                    anak: Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Center(
                        child: Text('Belum ada transaksi pada periode ini.'),
                      ),
                    ),
                  )
                else
                  for (final trx in lap.daftarTransaksi) ...[
                    KartuKontainer(
                      padding: const EdgeInsets.all(14),
                      saatDitekan: () => _bukaDetailTransaksi(trx),
                      anak: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        trx.nomorStruk,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: trx.apakahVoid
                                            ? TemaAplikasi.merahBahaya
                                                .withValues(alpha: 0.14)
                                            : TemaAplikasi.biruMuda,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        trx.apakahVoid
                                            ? 'VOID'
                                            : trx.metodeBayar.toUpperCase(),
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w800,
                                          color: trx.apakahVoid
                                              ? TemaAplikasi.merahBahaya
                                              : TemaAplikasi.biruTua,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '${UtilKeamanan.formatWaktu(trx.dibuatPada)} • Kasir: ${trx.namaKasir}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            UtilKeamanan.formatRupiah(trx.totalBayar),
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              decoration: trx.apakahVoid
                                  ? TextDecoration.lineThrough
                                  : null,
                              color: trx.apakahVoid
                                  ? TemaAplikasi.merahBahaya
                                  : TemaAplikasi.biruUtama,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
              ],
            ),
            ),
    );
  }
}
