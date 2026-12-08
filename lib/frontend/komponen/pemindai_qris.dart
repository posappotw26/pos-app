import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../backend/layanan/util_qris.dart';
import '../../config/tema_aplikasi.dart';

/// Halaman pemindai kamera langsung untuk membaca kode QRIS Statis Merchant.
/// Dilengkapi tombol lampu senter (flash) dan pintasan pilih gambar dari Galeri.
class PemindaiQris extends StatefulWidget {
  const PemindaiQris({super.key});

  @override
  State<PemindaiQris> createState() => _PemindaiQrisState();
}

class _PemindaiQrisState extends State<PemindaiQris> {
  final MobileScannerController _controller = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
    detectionSpeed: DetectionSpeed.normal,
  );

  bool _sudahTerbaca = false;
  bool _sedangBacaGaleri = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _saatDeteksi(BarcodeCapture capture) {
    if (_sudahTerbaca) return;
    for (final barcode in capture.barcodes) {
      final nilai = barcode.rawValue?.trim();
      if (nilai != null && nilai.isNotEmpty) {
        _sudahTerbaca = true;
        Navigator.of(context).pop(nilai);
        return;
      }
    }
  }

  Future<void> _pilihDariGaleri() async {
    if (_sedangBacaGaleri || _sudahTerbaca) return;
    final picker = ImagePicker();
    final file = await picker.pickImage(source: ImageSource.gallery);
    if (file == null || !mounted) return;

    setState(() => _sedangBacaGaleri = true);
    final hasil = await UtilQris.bacaQrDariFileGambar(file.path);
    if (!mounted) return;
    setState(() => _sedangBacaGaleri = false);

    if (hasil != null && hasil.isNotEmpty) {
      _sudahTerbaca = true;
      Navigator.of(context).pop(hasil);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Kode QR tidak terbaca dari gambar tersebut. Pastikan foto QRIS terlihat jelas dan tidak terpotong.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('Scan QRIS Merchant'),
        actions: [
          IconButton(
            tooltip: 'Lampu Senter',
            onPressed: () => _controller.toggleTorch(),
            icon: const Icon(Icons.flash_on_rounded),
          ),
          IconButton(
            tooltip: 'Ganti Kamera',
            onPressed: () => _controller.switchCamera(),
            icon: const Icon(Icons.cameraswitch_outlined),
          ),
        ],
      ),
      body: Stack(
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: _saatDeteksi,
            tapToFocus: true,
          ),

          // Bingkai bidik simetris di tengah layar
          Center(
            child: Container(
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: Colors.white,
                  width: 3,
                ),
                boxShadow: [
                  BoxShadow(
                    color: TemaAplikasi.biruAksen.withValues(alpha: 0.45),
                    blurRadius: 24,
                  ),
                ],
              ),
            ),
          ),

          // Panel instruksi & tombol Galeri di bagian bawah
          Positioned(
            left: 20,
            right: 20,
            bottom: 28,
            child: SafeArea(
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Arahkan kamera ke cetakan QRIS Statis Merchant toko Anda',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: TemaAplikasi.teksUtamaTerang,
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: OutlinedButton.icon(
                        onPressed: _sedangBacaGaleri ? null : _pilihDariGaleri,
                        icon: _sedangBacaGaleri
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.photo_library_outlined),
                        label: const Text('Pilih Gambar dari Galeri'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
