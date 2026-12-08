import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../backend/layanan/layanan_toko.dart';
import '../../backend/layanan/util_qris.dart';
import '../../backend/model/model_brand.dart';
import '../../backend/model/model_pengaturan.dart';
import '../../config/tema_aplikasi.dart';
import '../komponen/kartu_kontainer.dart';
import '../komponen/pemindai_qris.dart';

/// Halaman Pengaturan Pembayaran per Cabang:
/// Toggle Tunai & QRIS, Upload Gambar QRIS dari Galeri, Scan Kamera Langsung,
/// Validasi EMVCo QRIS Merchant otomatis, Preview Nama Merchant, & Test QRIS Rp 1.000.
class HalamanPembayaran extends StatefulWidget {
  const HalamanPembayaran({
    super.key,
    required this.ownerId,
    required this.brand,
    required this.cabang,
  });

  final String ownerId;
  final Brand brand;
  final Cabang cabang;

  @override
  State<HalamanPembayaran> createState() => _HalamanPembayaranState();
}

class _HalamanPembayaranState extends State<HalamanPembayaran> {
  final TextEditingController _ctrlPayload = TextEditingController();
  PengaturanBayar? _pengaturan;
  HasilValidasiQris? _hasilValidasi;
  bool _memuat = true;
  bool _sedangBacaGambar = false;
  bool _sedangSimpan = false;

  @override
  void initState() {
    super.initState();
    _muatData();
  }

  @override
  void dispose() {
    _ctrlPayload.dispose();
    super.dispose();
  }

  Future<void> _muatData() async {
    final data = await LayananToko.instansi.ambilAtauBuatPengaturanBayar(
      cabangId: widget.cabang.id,
      ownerId: widget.ownerId,
    );
    if (!mounted) return;
    _ctrlPayload.text = data.qrisStatisPayload;
    setState(() {
      _pengaturan = data;
      _hasilValidasi = data.qrisStatisPayload.isNotEmpty
          ? UtilQris.validasiQrisMerchant(data.qrisStatisPayload)
          : null;
      _memuat = false;
    });
  }

  void _terapkanPayloadBaru(String teks, {bool aktifkanOtomatis = false}) {
    final bersih = teks.trim();
    _ctrlPayload.text = bersih;
    if (bersih.isEmpty) {
      setState(() => _hasilValidasi = null);
      return;
    }
    final cek = UtilQris.validasiQrisMerchant(bersih);
    setState(() {
      _hasilValidasi = cek;
      if (cek.valid && aktifkanOtomatis && _pengaturan != null) {
        _pengaturan = _pengaturan!.salinDengan(
          qrisAktif: true,
          qrisStatisPayload: bersih,
          namaMerchantQris: cek.namaMerchant,
        );
      }
    });
  }

  Future<void> _unggahGambarQrisDariGaleri() async {
    if (_sedangBacaGambar) return;
    final picker = ImagePicker();
    final file = await picker.pickImage(source: ImageSource.gallery);
    if (file == null || !mounted) return;

    setState(() => _sedangBacaGambar = true);
    final hasilDecode = await UtilQris.bacaQrDariFileGambar(file.path);
    if (!mounted) return;
    setState(() => _sedangBacaGambar = false);

    if (hasilDecode == null || hasilDecode.isEmpty) {
      _tampilkanPesan(
        'Kode QR tidak terdeteksi dari gambar tersebut. Pastikan gambar QRIS jelas, terang, dan tidak terpotong.',
      );
      return;
    }

    _terapkanPayloadBaru(hasilDecode, aktifkanOtomatis: true);
    final cek = _hasilValidasi;
    if (cek != null && cek.valid) {
      _tampilkanPesan('QRIS Merchant "${cek.namaMerchant}" berhasil terbaca!');
    } else if (cek != null) {
      _tampilkanPesan(cek.pesan);
    }
  }

  Future<void> _scanQrisViaKamera() async {
    final hasilScan = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const PemindaiQris()),
    );
    if (hasilScan == null || hasilScan.isEmpty || !mounted) return;

    _terapkanPayloadBaru(hasilScan, aktifkanOtomatis: true);
    final cek = _hasilValidasi;
    if (cek != null && cek.valid) {
      _tampilkanPesan('QRIS Merchant "${cek.namaMerchant}" berhasil dipindai!');
    } else if (cek != null) {
      _tampilkanPesan(cek.pesan);
    }
  }

  Future<void> _simpan() async {
    final p = _pengaturan;
    if (p == null || _sedangSimpan) return;

    final payload = _ctrlPayload.text.trim();
    String namaMerchant = '';

    if (p.qrisAktif && payload.isEmpty) {
      _tampilkanPesan(
        'Unggah gambar atau scan QRIS Statis Merchant terlebih dahulu untuk mengaktifkan metode QRIS.',
      );
      return;
    }

    if (payload.isNotEmpty) {
      final cek = UtilQris.validasiQrisMerchant(payload);
      setState(() => _hasilValidasi = cek);
      if (!cek.valid) {
        _tampilkanPesan(cek.pesan);
        return;
      }
      namaMerchant = cek.namaMerchant;
    }

    if (!p.tunaiAktif && !p.qrisAktif) {
      _tampilkanPesan('Minimal aktifkan salah satu metode pembayaran.');
      return;
    }

    setState(() => _sedangSimpan = true);
    final terbaru = p.salinDengan(
      qrisStatisPayload: payload,
      namaMerchantQris: namaMerchant,
    );
    final res = await LayananToko.instansi.simpanPengaturanBayar(terbaru);
    if (!mounted) return;
    setState(() {
      _pengaturan = terbaru;
      _sedangSimpan = false;
    });
    _tampilkanPesan(res.pesan);
  }

  void _testQrisSeribu() {
    final payload = _ctrlPayload.text.trim();
    final cek = UtilQris.validasiQrisMerchant(payload);
    if (!cek.valid) {
      setState(() => _hasilValidasi = cek);
      _tampilkanPesan(cek.pesan);
      return;
    }

    // QRIS Statis: tampilkan QR merchant apa adanya untuk uji coba scan.
    final qrisStatis = payload;

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Test QRIS Statis',
          textAlign: TextAlign.center,
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              cek.namaMerchant,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                color: TemaAplikasi.biruUtama,
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Uji coba scan Rp 1.000',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: TemaAplikasi.garisTerang, width: 1.5),
              ),
              child: QrImageView(
                data: qrisStatis,
                size: 210,
                backgroundColor: Colors.white,
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Scan QR di atas menggunakan aplikasi Bank / E-Wallet Anda, lalu ketik nominal Rp 1.000. QR ini QRIS Statis: nominal diinput oleh pelanggan.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, height: 1.4),
            ),
          ],
        ),
        actions: [
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Selesai Test'),
            ),
          ),
        ],
      ),
    );
  }

  void _tampilkanPesan(String pesan) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(pesan), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = _pengaturan;
    final qrisValid = _hasilValidasi?.valid == true;

    return Scaffold(
      appBar: AppBar(
        title: Text('Pembayaran • ${widget.cabang.nama}'),
      ),
      body: _memuat || p == null
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      // 1. Toggle Metode Pembayaran Cabang
                      KartuKontainer(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        anak: Column(
                          children: [
                            SwitchListTile(
                              secondary: Container(
                                padding: const EdgeInsets.all(9),
                                decoration: BoxDecoration(
                                  color: TemaAplikasi.biruMuda,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(
                                  Icons.payments_outlined,
                                  color: TemaAplikasi.biruUtama,
                                ),
                              ),
                              title: const Text(
                                'Pembayaran Tunai',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                              subtitle: const Text(
                                'Berjalan 100% offline dengan hitung kembalian otomatis',
                                style: TextStyle(fontSize: 12.5),
                              ),
                              value: p.tunaiAktif,
                              activeTrackColor: TemaAplikasi.biruUtama,
                              onChanged: (v) => setState(
                                () =>
                                    _pengaturan = p.salinDengan(tunaiAktif: v),
                              ),
                            ),
                            const Divider(height: 1),
                            SwitchListTile(
                              secondary: Container(
                                padding: const EdgeInsets.all(9),
                                decoration: BoxDecoration(
                                  color: TemaAplikasi.biruMuda,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(
                                  Icons.qr_code_2_rounded,
                                  color: TemaAplikasi.biruUtama,
                                ),
                              ),
                              title: const Text(
                                'QRIS Statis (0 Biaya Admin)',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                              subtitle: const Text(
                                'Ubah QRIS Statis cabang menjadi nominal otomatis',
                                style: TextStyle(fontSize: 12.5),
                              ),
                              value: p.qrisAktif,
                              activeTrackColor: TemaAplikasi.biruUtama,
                              onChanged: (v) => setState(
                                () => _pengaturan = p.salinDengan(qrisAktif: v),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),

                      // 2. Kartu Setup QRIS Statis Merchant (Galeri & Kamera)
                      KartuKontainer(
                        padding: const EdgeInsets.all(18),
                        anak: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text(
                              'Setup QRIS Statis Merchant',
                              style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Unggah gambar QRIS dari Galeri atau scan langsung cetakan QRIS Merchant resmi toko Anda (Bank / GoPay / DANA / OVO / ShopeePay, dll).',
                              style: TextStyle(fontSize: 13, height: 1.45),
                            ),
                            const SizedBox(height: 16),

                            // 2 Tombol Aksi Utama Simetris: Galeri & Kamera
                            Row(
                              children: [
                                Expanded(
                                  child: ElevatedButton.icon(
                                    onPressed: _sedangBacaGambar
                                        ? null
                                        : _unggahGambarQrisDariGaleri,
                                    style: ElevatedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                      ),
                                    ),
                                    icon: _sedangBacaGambar
                                        ? const SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white,
                                            ),
                                          )
                                        : const Icon(
                                            Icons.photo_library_outlined,
                                            size: 20,
                                          ),
                                    label: const Text('Upload Galeri'),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: _sedangBacaGambar
                                        ? null
                                        : _scanQrisViaKamera,
                                    style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                      ),
                                    ),
                                    icon: const Icon(
                                      Icons.qr_code_scanner_rounded,
                                      size: 20,
                                    ),
                                    label: const Text('Scan Kamera'),
                                  ),
                                ),
                              ],
                            ),

                            if (_sedangBacaGambar) ...[
                              const SizedBox(height: 14),
                              const Center(
                                child: Text(
                                  'Membaca & memvalidasi kode QRIS dari gambar...',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: TemaAplikasi.biruUtama,
                                  ),
                                ),
                              ),
                            ],

                            // Preview Hasil Validasi QRIS Merchant
                            if (_hasilValidasi != null) ...[
                              const SizedBox(height: 16),
                              Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: qrisValid
                                      ? TemaAplikasi.biruMuda
                                          .withValues(alpha: 0.45)
                                      : TemaAplikasi.merahBahaya
                                          .withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: qrisValid
                                        ? TemaAplikasi.biruUtama
                                        : TemaAplikasi.merahBahaya,
                                    width: 1.4,
                                  ),
                                ),
                                child: qrisValid
                                    ? Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.all(6),
                                            decoration: BoxDecoration(
                                              color: Colors.white,
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                              border: Border.all(
                                                color: TemaAplikasi.garisTerang,
                                              ),
                                            ),
                                            child: QrImageView(
                                              data: _ctrlPayload.text.trim(),
                                              size: 76,
                                              backgroundColor: Colors.white,
                                            ),
                                          ),
                                          const SizedBox(width: 14),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  children: [
                                                    const Icon(
                                                      Icons.verified_rounded,
                                                      size: 17,
                                                      color: TemaAplikasi
                                                          .hijauSukses,
                                                    ),
                                                    const SizedBox(width: 5),
                                                    const Expanded(
                                                      child: Text(
                                                        'QRIS Merchant Terverifikasi',
                                                        style: TextStyle(
                                                          fontSize: 12,
                                                          fontWeight:
                                                              FontWeight.w800,
                                                          color: TemaAplikasi
                                                              .hijauSukses,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 4),
                                                Text(
                                                  'Terdeteksi: ${_hasilValidasi!.namaMerchant}',
                                                  style: const TextStyle(
                                                    fontSize: 14.5,
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                                ),
                                                if (_hasilValidasi!
                                                    .kotaMerchant.isNotEmpty)
                                                  Text(
                                                    'Kota: ${_hasilValidasi!.kotaMerchant}',
                                                    style: const TextStyle(
                                                      fontSize: 12,
                                                    ),
                                                  ),
                                                const SizedBox(height: 3),
                                                const Text(
                                                  'EMVCo • IDR (360) • ID • CRC16 Valid',
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w600,
                                                    color:
                                                        TemaAplikasi.biruUtama,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      )
                                    : Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const Icon(
                                            Icons.error_outline_rounded,
                                            color: TemaAplikasi.merahBahaya,
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                const Text(
                                                  'QRIS Ditolak',
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.w800,
                                                    color: TemaAplikasi
                                                        .merahBahaya,
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  _hasilValidasi!.pesan,
                                                  style: const TextStyle(
                                                    fontSize: 12.5,
                                                    height: 1.35,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                              ),
                            ],

                            const SizedBox(height: 14),

                            // Tombol Test QRIS Rp 1.000
                            OutlinedButton.icon(
                              onPressed: qrisValid ? _testQrisSeribu : null,
                              icon: const Icon(Icons.qr_code_2_rounded),
                              label: const Text(
                                'Test QRIS Statis (Rp 1.000)',
                              ),
                            ),

                            const SizedBox(height: 8),

                            // Opsi lanjutan (input manual / simulasi demo) agar layar utama tetap bersih
                            Theme(
                              data: Theme.of(context).copyWith(
                                dividerColor: Colors.transparent,
                              ),
                              child: ExpansionTile(
                                tilePadding: EdgeInsets.zero,
                                childrenPadding:
                                    const EdgeInsets.only(top: 6, bottom: 4),
                                title: const Text(
                                  'Opsi Lanjutan (Payload Manual / Demo)',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: TemaAplikasi.biruUtama,
                                  ),
                                ),
                                children: [
                                  TextField(
                                    controller: _ctrlPayload,
                                    maxLines: 3,
                                    onChanged: (v) => _terapkanPayloadBaru(v),
                                    decoration: const InputDecoration(
                                      labelText: 'Payload EMVCo QRIS Statis',
                                      hintText: '00020101021126...',
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      if (_ctrlPayload.text.isNotEmpty)
                                        TextButton(
                                          onPressed: () =>
                                              _terapkanPayloadBaru(''),
                                          style: TextButton.styleFrom(
                                            foregroundColor:
                                                TemaAplikasi.merahBahaya,
                                          ),
                                          child: const Text('Bersihkan'),
                                        )
                                      else
                                        const SizedBox.shrink(),
                                      TextButton.icon(
                                        onPressed: () {
                                          final contoh =
                                              UtilQris.buatContohQrisDemo(
                                            '${widget.brand.nama} ${widget.cabang.nama}',
                                          );
                                          _terapkanPayloadBaru(
                                            contoh,
                                            aktifkanOtomatis: true,
                                          );
                                        },
                                        icon: const Icon(
                                          Icons.auto_fix_high_rounded,
                                          size: 17,
                                        ),
                                        label: const Text('Gunakan QRIS Demo'),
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

                      // 3. Catatan Informasi Gratis 0 Biaya Admin
                      KartuKontainer(
                        warnaLatar:
                            TemaAplikasi.biruMuda.withValues(alpha: 0.45),
                        anak: const Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.info_outline_rounded,
                              color: TemaAplikasi.biruUtama,
                            ),
                            SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'QRIS Statis ditampilkan apa adanya (QR merchant resmi) dan diproses 100% lokal tanpa biaya admin tambahan (Rp 0). Dana masuk langsung ke rekening merchant Anda, nominal diinput pelanggan, dan status lunas dikonfirmasi manual oleh kasir.',
                                style: TextStyle(fontSize: 12.5, height: 1.45),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // Tombol Simpan Permanen di Bawah Layar
                SafeArea(
                  top: false,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                    decoration: const BoxDecoration(
                      border: Border(
                        top: BorderSide(color: TemaAplikasi.garisTerang),
                      ),
                    ),
                    child: ElevatedButton.icon(
                      onPressed: _sedangSimpan ? null : _simpan,
                      icon: const Icon(Icons.check_circle_outline_rounded),
                      label: const Text('Simpan Pengaturan Pembayaran'),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
