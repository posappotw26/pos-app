import 'package:flutter/material.dart';

import '../../backend/layanan/layanan_struk.dart';
import '../../backend/layanan/layanan_toko.dart';
import '../../backend/model/model_brand.dart';
import '../../backend/model/model_pengaturan.dart';
import '../../config/tema_aplikasi.dart';
import '../komponen/banner_konteks_toko.dart';
import '../komponen/kartu_kontainer.dart';
import '../komponen/notifikasi_popup.dart';
import '../komponen/pratinjau_struk.dart';

/// Halaman Pengaturan Struk & Printer Thermal Bluetooth (dilengkapi Live Preview).
/// Pada mode Staff, hanya menampilkan Pengaturan Printer Bluetooth sesuai docs/ALUR_APLIKASI.md.
class HalamanStruk extends StatefulWidget {
  const HalamanStruk({
    super.key,
    required this.ownerId,
    required this.brand,
    required this.cabang,
    this.modeStaffHanyaPrinter = false,
  });

  final String ownerId;
  final Brand brand;
  final Cabang cabang;
  final bool modeStaffHanyaPrinter;

  @override
  State<HalamanStruk> createState() => _HalamanStrukState();
}

class _HalamanStrukState extends State<HalamanStruk> {
  final TextEditingController _ctrlFooter = TextEditingController();
  PengaturanStruk? _pengaturan;
  bool _memuat = true;
  bool _sedangScan = false;
  bool _sedangTestPrint = false;
  bool _sedangHubung = false;

  @override
  void initState() {
    super.initState();
    _muatData();
  }

  @override
  void dispose() {
    _ctrlFooter.dispose();
    super.dispose();
  }

  Future<void> _muatData() async {
    final data = await LayananToko.instansi.ambilAtauBuatPengaturanStruk(
      cabangId: widget.cabang.id,
      ownerId: widget.ownerId,
    );
    if (!mounted) return;
    _ctrlFooter.text = data.pesanFooter;
    setState(() {
      _pengaturan = data;
      _memuat = false;
    });
  }

  String get _namaPrinterTampil =>
      LayananStruk.instansi.ekstrakNamaPrinter(
        _pengaturan?.namaPrinterTerakhir ?? '',
      );

  Future<void> _simpan(
    PengaturanStruk? dengan,
  ) async {
    final p = _pengaturan;
    if (p == null) return;
    final terbaru = (dengan ?? p).salinDengan(
      pesanFooter: _ctrlFooter.text.trim(),
    );
    final res = await LayananToko.instansi.simpanPengaturanStruk(terbaru);
    if (!mounted) return;
    setState(() => _pengaturan = terbaru);
    NotifikasiPopup.tampilkan(context, res.pesan);
  }

  /// Scan printer Bluetooth asli: minta izin, lalu tampilkan daftar perangkat
  /// yang sudah di-pair di Android untuk dipilih & disambungkan.
  Future<void> _scanPrinter() async {
    if (_sedangScan) return;
    setState(() => _sedangScan = true);

    final daftar = await LayananStruk.instansi.ambilDaftarPrinterPaired();
    if (!mounted) return;
    setState(() => _sedangScan = false);

    if (daftar.isEmpty) {
      NotifikasiPopup.tampilkan(
        context,
        'Tidak menemukan printer. Pastikan Bluetooth HP aktif, izin "Perangkat Sekitar" diberikan, dan printer sudah di-pair di Pengaturan Bluetooth Android.',
        tipe: TipePopup.peringatan,
      );
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Pilih Printer Bluetooth',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              const Text(
                'Hanya menampilkan perangkat yang sudah di-pair di Bluetooth Android.',
                style: TextStyle(fontSize: 12.5),
              ),
              const SizedBox(height: 12),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final info in daftar)
                      ListTile(
                        leading: const Icon(
                          Icons.print_rounded,
                          color: TemaAplikasi.biruUtama,
                        ),
                        title: Text(
                          info.name,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(info.macAdress),
                        onTap: () => _pilihPrinter(
                          '${info.name}|${info.macAdress}',
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pilihPrinter(String nilaiPrinter) async {
    Navigator.of(context).pop(); // tutup sheet daftar
    setState(() => _sedangHubung = true);
    final mac = LayananStruk.instansi.ekstrakMacPrinter(nilaiPrinter);
    final hasil = mac != null
        ? await LayananStruk.instansi.sambungkanPrinter(mac)
        : (sukses: false, pesan: 'Alamat printer tidak valid.');
    if (!mounted) return;
    setState(() => _sedangHubung = false);

    if (!hasil.sukses) {
      NotifikasiPopup.tampilkan(context, hasil.pesan);
      return;
    }

    setState(() {
      _pengaturan = _pengaturan!.salinDengan(
        namaPrinterTerakhir: nilaiPrinter,
      );
    });
    await _simpan(null);
  }

  Future<void> _testPrint() async {
    if (_sedangTestPrint) return;
    setState(() => _sedangTestPrint = true);
    final hasil = await LayananStruk.instansi.cetakTestPrint(
      pengaturan: _pengaturan!,
      namaBrand: widget.brand.nama,
      cabang: widget.cabang,
    );
    if (!mounted) return;
    setState(() => _sedangTestPrint = false);
    NotifikasiPopup.tampilkan(context, hasil.pesan);
  }

  @override
  Widget build(BuildContext context) {
    final p = _pengaturan;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.modeStaffHanyaPrinter
              ? 'Printer Bluetooth'
              : 'Kelola Struk & Cetak',
        ),
      ),
      body: _memuat || p == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                BannerKonteksToko(
                  namaBrand: widget.brand.nama,
                  namaCabang: widget.cabang.nama,
                ),
                // Pengaturan Printer Thermal Bluetooth
                KartuKontainer(
                  anak: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Printer Thermal Bluetooth',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 10),

                      // Status printer terpilih
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: _namaPrinterTampil.isNotEmpty
                              ? TemaAplikasi.hijauSukses.withValues(alpha: 0.08)
                              : TemaAplikasi.oranyePeringatan
                                  .withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: _namaPrinterTampil.isNotEmpty
                                ? TemaAplikasi.hijauSukses
                                : TemaAplikasi.oranyePeringatan,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              _namaPrinterTampil.isNotEmpty
                                  ? Icons.bluetooth_connected_rounded
                                  : Icons.bluetooth_disabled_rounded,
                              color: _namaPrinterTampil.isNotEmpty
                                  ? TemaAplikasi.hijauSukses
                                  : TemaAplikasi.oranyePeringatan,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _namaPrinterTampil.isNotEmpty
                                        ? _namaPrinterTampil
                                        : 'Belum ada printer tersambung',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  if (_namaPrinterTampil.isNotEmpty)
                                    Text(
                                      LayananStruk.instansi.ekstrakMacPrinter(
                                        _pengaturan!.namaPrinterTerakhir,
                                      ) ?? '',
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed:
                                  (_sedangScan || _sedangHubung) ? null : _scanPrinter,
                              icon: _sedangScan || _sedangHubung
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.bluetooth_searching),
                              label: Text(
                                _sedangHubung
                                    ? 'Menyambung...'
                                    : 'Scan & Pilih Printer',
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: _sedangTestPrint ? null : _testPrint,
                              icon: _sedangTestPrint
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.print_rounded),
                              label: const Text('Test Print'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'Ukuran Kertas',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(
                            value: '58mm',
                            label: Text('58mm (Portable)'),
                          ),
                          ButtonSegment(
                            value: '80mm',
                            label: Text('80mm (Meja)'),
                          ),
                        ],
                        selected: {p.ukuranKertas},
                        onSelectionChanged: (s) => setState(
                          () => _pengaturan = p.salinDengan(ukuranKertas: s.first),
                        ),
                      ),
                      const SizedBox(height: 6),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Auto-Print Setelah Bayar'),
                        value: p.autoPrint,
                        activeTrackColor: TemaAplikasi.biruUtama,
                        onChanged: (v) => setState(
                          () => _pengaturan = p.salinDengan(autoPrint: v),
                        ),
                      ),
                    ],
                  ),
                ),

                if (!widget.modeStaffHanyaPrinter) ...[
                  const SizedBox(height: 14),

                  // Toggle Elemen Struk
                  KartuKontainer(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    anak: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Pengaturan Elemen Struk',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const Text(
                          'Nama Brand, No. Struk, Tanggal, Detail Item, & Ringkasan Bayar bersifat permanen.',
                          style: TextStyle(fontSize: 12),
                        ),
                        const SizedBox(height: 8),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Tampilkan Logo (Hitam-Putih)'),
                          value: p.tampilLogo,
                          activeTrackColor: TemaAplikasi.biruUtama,
                          onChanged: (v) => setState(
                            () => _pengaturan = p.salinDengan(tampilLogo: v),
                          ),
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Tampilkan Nama Cabang & Alamat'),
                          value: p.tampilAlamat,
                          activeTrackColor: TemaAplikasi.biruUtama,
                          onChanged: (v) => setState(
                            () => _pengaturan = p.salinDengan(tampilAlamat: v),
                          ),
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Tampilkan No. Telepon Cabang'),
                          value: p.tampilTelepon,
                          activeTrackColor: TemaAplikasi.biruUtama,
                          onChanged: (v) => setState(
                            () => _pengaturan = p.salinDengan(tampilTelepon: v),
                          ),
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Tampilkan Nama Kasir'),
                          value: p.tampilNamaKasir,
                          activeTrackColor: TemaAplikasi.biruUtama,
                          onChanged: (v) => setState(
                            () => _pengaturan = p.salinDengan(tampilNamaKasir: v),
                          ),
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Tampilkan Pesan Penutup (Footer)'),
                          value: p.tampilFooter,
                          activeTrackColor: TemaAplikasi.biruUtama,
                          onChanged: (v) => setState(
                            () => _pengaturan = p.salinDengan(tampilFooter: v),
                          ),
                        ),
                        if (p.tampilFooter)
                          TextField(
                            controller: _ctrlFooter,
                            onChanged: (v) => setState(
                              () => _pengaturan = p.salinDengan(pesanFooter: v),
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Pesan Footer Struk',
                            ),
                          ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Live Preview Struk
                  const Text(
                    'Live Preview Struk',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  PratinjauStruk(
                    pengaturan: p,
                    namaBrand: widget.brand.nama,
                    cabang: widget.cabang,
                  ),
                ],

                const SizedBox(height: 18),
                ElevatedButton(
                  onPressed: () => _simpan(null),
                  child: const Text('Simpan Pengaturan'),
                ),
              ],
            ),
    );
  }
}
