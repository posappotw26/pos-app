import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../backend/layanan/layanan_toko.dart';
import '../../backend/layanan/util_qris.dart';
import '../../backend/model/model_brand.dart';
import '../../backend/model/model_pengaturan.dart';
import '../../config/tema_aplikasi.dart';
import '../komponen/banner_konteks_toko.dart';
import '../komponen/kartu_kontainer.dart';
import '../komponen/notifikasi_popup.dart';
import '../komponen/tampilan_qris.dart';

/// Halaman Pengaturan Pembayaran per Cabang:
/// Toggle Tunai & QRIS Statis, Upload Gambar QRIS biasa dari Galeri (tanpa syarat),
/// & Preview QRIS Statis.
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
  PengaturanBayar? _pengaturan;
  bool _memuat = true;
  bool _sedangBacaGambar = false;
  bool _sedangSimpan = false;
  late TextEditingController _ctrlNamaMerchant;

  @override
  void initState() {
    super.initState();
    _ctrlNamaMerchant = TextEditingController();
    _muatData();
  }

  @override
  void dispose() {
    _ctrlNamaMerchant.dispose();
    super.dispose();
  }

  Future<void> _muatData() async {
    final data = await LayananToko.instansi.ambilAtauBuatPengaturanBayar(
      cabangId: widget.cabang.id,
      ownerId: widget.ownerId,
    );
    if (!mounted) return;
    _ctrlNamaMerchant.text = data.namaMerchantQris;
    setState(() {
      _pengaturan = data;
      _memuat = false;
    });
  }

  bool get _adaQris =>
      (_pengaturan?.qrisStatisPayload ?? '').trim().isNotEmpty;

  /// Upload gambar QRIS biasa dari Galeri (bebas tanpa syarat).
  Future<void> _unggahGambarQrisDariGaleri() async {
    if (_sedangBacaGambar) return;
    final picker = ImagePicker();
    final file = await picker.pickImage(source: ImageSource.gallery);
    if (file == null || !mounted) return;

    setState(() => _sedangBacaGambar = true);
    final hasil = await UtilQris.kompresGambarQrisStatis(file.path);
    if (!mounted) return;
    setState(() => _sedangBacaGambar = false);

    if (hasil == null || hasil.isEmpty) {
      _tampilkanPesan('Gambar gagal dibaca. Coba pilih file gambar lain.');
      return;
    }

    setState(() {
      _pengaturan = _pengaturan!.salinDengan(
        qrisStatisPayload: hasil,
        qrisAktif: true,
      );
    });
    _tampilkanPesan('Gambar QRIS berhasil diunggah. Tekan Simpan untuk menerapkan.');
  }

  Future<void> _hapusQris() async {
    final p = _pengaturan;
    if (p == null) return;
    setState(() {
      _pengaturan = p.salinDengan(
        qrisStatisPayload: '',
        qrisAktif: false,
        namaMerchantQris: '',
      );
      _ctrlNamaMerchant.clear();
    });
  }

  Future<void> _simpan() async {
    final p = _pengaturan;
    if (p == null || _sedangSimpan) return;

    if (p.qrisAktif && !_adaQris) {
      _tampilkanPesan(
        'Unggah gambar QRIS terlebih dahulu untuk mengaktifkan metode QRIS.',
      );
      return;
    }

    if (!p.tunaiAktif && !p.qrisAktif) {
      _tampilkanPesan('Minimal aktifkan salah satu metode pembayaran.');
      return;
    }

    setState(() => _sedangSimpan = true);
    final terbaru = p.salinDengan(
      namaMerchantQris: _ctrlNamaMerchant.text.trim(),
    );
    final res = await LayananToko.instansi.simpanPengaturanBayar(terbaru);
    if (!mounted) return;
    setState(() {
      _pengaturan = terbaru;
      _sedangSimpan = false;
    });
    _tampilkanPesan(res.pesan);
  }

  void _tampilkanPesan(String pesan) {
    NotifikasiPopup.tampilkan(context, pesan);
  }

  @override
  Widget build(BuildContext context) {
    final p = _pengaturan;
    final temaGelap = Theme.of(context).brightness == Brightness.dark;
    final warnaGaris =
        temaGelap ? TemaAplikasi.garisGelap : TemaAplikasi.garisTerang;
    final teksSekunder = temaGelap
        ? TemaAplikasi.teksSekunderGelap
        : TemaAplikasi.teksSekunderTerang;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kelola Pembayaran'),
      ),
      body: _memuat || p == null
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      BannerKonteksToko(
                        namaBrand: widget.brand.nama,
                        namaCabang: widget.cabang.nama,
                      ),
                      // 1. Toggle Metode Pembayaran Cabang
                      KartuKontainer(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        anak: Column(
                          children: [
                            SwitchListTile(
                              secondary: Container(
                                padding: const EdgeInsets.all(9),
                                decoration: BoxDecoration(
                                  color: temaGelap
                                      ? const Color(0xFF1E3A5F)
                                      : TemaAplikasi.biruMuda,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(
                                  Icons.payments_outlined,
                                  color: temaGelap
                                      ? const Color(0xFF60A5FA)
                                      : TemaAplikasi.biruUtama,
                                ),
                              ),
                              title: const Text(
                                'Pembayaran Tunai',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                              subtitle: const Text(
                                'Terima pembayaran tunai dengan hitung kembalian otomatis',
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
                                  color: temaGelap
                                      ? const Color(0xFF1E3A5F)
                                      : TemaAplikasi.biruMuda,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(
                                  Icons.qr_code_2_rounded,
                                  color: temaGelap
                                      ? const Color(0xFF60A5FA)
                                      : TemaAplikasi.biruUtama,
                                ),
                              ),
                              title: const Text(
                                'Pembayaran QRIS',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                              subtitle: const Text(
                                'Tampilkan gambar QRIS saat pelanggan membayar',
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

                      // 2. Kartu Upload Gambar QRIS
                      KartuKontainer(
                        padding: const EdgeInsets.all(18),
                        anak: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text(
                              'QR Code / QRIS',
                              style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Unggah gambar QR Code / QRIS yang Anda miliki. Gambar ini akan ditampilkan di layar saat pelanggan memilih Pembayaran QRIS.',
                              style: TextStyle(
                                fontSize: 13,
                                height: 1.45,
                                color: teksSekunder,
                              ),
                            ),
                            const SizedBox(height: 16),

                            // Preview Gambar QRIS
                            if (_adaQris) ...[
                              Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: temaGelap
                                      ? const Color(0xFF162235)
                                      : TemaAplikasi.biruMuda
                                          .withValues(alpha: 0.55),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Column(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: TampilanQris(
                                        data: p.qrisStatisPayload,
                                        size: 180,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    const Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.verified_rounded,
                                          size: 17,
                                          color: TemaAplikasi.hijauSukses,
                                        ),
                                        SizedBox(width: 6),
                                        Text(
                                          'Gambar QRIS Siap Dipakai',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: TemaAplikasi.hijauSukses,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: _sedangBacaGambar
                                          ? null
                                          : _unggahGambarQrisDariGaleri,
                                      icon: const Icon(
                                        Icons.photo_library_outlined,
                                        size: 19,
                                      ),
                                      label: const Text('Ganti Gambar'),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: _hapusQris,
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor:
                                            TemaAplikasi.merahBahaya,
                                        side: const BorderSide(
                                          color: TemaAplikasi.merahBahaya,
                                        ),
                                      ),
                                      icon: const Icon(
                                        Icons.delete_outline_rounded,
                                        size: 19,
                                      ),
                                      label: const Text('Hapus QRIS'),
                                    ),
                                  ),
                                ],
                              ),
                            ] else
                              ElevatedButton.icon(
                                onPressed: _sedangBacaGambar
                                    ? null
                                    : _unggahGambarQrisDariGaleri,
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
                                        Icons.upload_rounded,
                                        size: 20,
                                      ),
                                label: Text(
                                  _sedangBacaGambar
                                      ? 'Memproses Gambar...'
                                      : 'Upload Gambar QRIS',
                                ),
                              ),

                            const SizedBox(height: 16),

                            // Nama Merchant (opsional)
                            TextField(
                              controller: _ctrlNamaMerchant,
                              textCapitalization: TextCapitalization.words,
                              decoration: const InputDecoration(
                                labelText: 'Nama Merchant QRIS (Opsional)',
                                hintText: 'Misal: Toko Barokah',
                                prefixIcon: Icon(Icons.storefront_outlined),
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
                    decoration: BoxDecoration(
                      color: temaGelap
                          ? TemaAplikasi.permukaanGelap
                          : TemaAplikasi.permukaanTerang,
                      border: Border(
                        top: BorderSide(color: warnaGaris),
                      ),
                    ),
                    child: ElevatedButton.icon(
                      onPressed: _sedangSimpan ? null : _simpan,
                      icon: _sedangSimpan
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.check_circle_outline_rounded),
                      label: const Text('Simpan Pengaturan Pembayaran'),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
