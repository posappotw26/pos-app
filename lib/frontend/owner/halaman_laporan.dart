import 'package:flutter/material.dart';

import '../../backend/layanan/layanan_kasir.dart';
import '../../backend/layanan/layanan_toko.dart';
import '../../backend/layanan/util_keamanan.dart';
import '../../backend/model/model_brand.dart';
import '../../backend/model/model_pengaturan.dart';
import '../../backend/model/model_transaksi.dart';
import '../../config/config_aplikasi.dart';
import '../../config/tema_aplikasi.dart';
import '../komponen/dialog_pin_owner.dart';
import '../komponen/grafik_penjualan.dart';
import '../komponen/kartu_kontainer.dart';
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
  });

  final String ownerId;
  final Brand brand;
  final Cabang cabangAktif;
  final bool modeStaffHanyaRiwayat;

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
      periode: widget.modeStaffHanyaRiwayat ? PeriodeLaporan.bulan : _periode,
      tanggalAcuan: _tanggalAcuan,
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
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: trx.bisaCetakUlang
                          ? () {
                              Navigator.pop(ctx);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Mencetak ulang struk ${trx.nomorStruk}...',
                                  ),
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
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
                      onPressed: () {
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Struk digital ${trx.nomorStruk} siap dibagikan.',
                            ),
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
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
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Transaksi ${trx.nomorStruk} berhasil dibatalkan (Void).'),
        behavior: SnackBarBehavior.floating,
      ),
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
              ? 'Riwayat Transaksi • ${widget.cabangAktif.nama}'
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
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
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

                if (!widget.modeStaffHanyaRiwayat) ...[
                  // Filter Periode & Cabang
                  SegmentedButton<PeriodeLaporan>(
                    segments: const [
                      ButtonSegment(
                        value: PeriodeLaporan.hari,
                        label: Text('Hari'),
                      ),
                      ButtonSegment(
                        value: PeriodeLaporan.minggu,
                        label: Text('Minggu'),
                      ),
                      ButtonSegment(
                        value: PeriodeLaporan.bulan,
                        label: Text('Bulan'),
                      ),
                      ButtonSegment(
                        value: PeriodeLaporan.tahun,
                        label: Text('Tahun'),
                      ),
                    ],
                    selected: {_periode},
                    onSelectionChanged: (s) {
                      setState(() => _periode = s.first);
                      _muatLaporan();
                    },
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      ChoiceChip(
                        label: Text('Cabang: ${widget.cabangAktif.nama}'),
                        selected: !_gabunganSemuaCabang,
                        onSelected: (_) {
                          setState(() => _gabunganSemuaCabang = false);
                          _muatLaporan();
                        },
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: Text('Semua Cabang (${widget.brand.nama})'),
                        selected: _gabunganSemuaCabang,
                        onSelected: (_) {
                          setState(() => _gabunganSemuaCabang = true);
                          _muatLaporan();
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Kartu Ringkasan Omzet
                  KartuKontainer(
                    warnaLatar: TemaAplikasi.biruUtama,
                    warnaGaris: TemaAplikasi.biruTua,
                    anak: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Total Omzet (${_tanggalAcuan.day}/${_tanggalAcuan.month}/${_tanggalAcuan.year})',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.9),
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          UtilKeamanan.formatRupiah(lap.totalOmzet),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 26,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Transaksi: ${lap.jumlahTransaksi}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Text(
                              'Tunai: ${UtilKeamanan.formatRupiah(lap.omzetTunai)}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Align(
                          alignment: Alignment.centerRight,
                          child: Text(
                            'QRIS: ${UtilKeamanan.formatRupiah(lap.omzetQris)}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12.5,
                            ),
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
                        GrafikPenjualan(titikGrafik: lap.titikGrafik),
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
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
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
                                    Text(
                                      trx.nomorStruk,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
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
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ],
                            ),
                          ),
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
    );
  }
}
