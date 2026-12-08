import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'package:share_plus/share_plus.dart';

import '../model/model_brand.dart';
import '../model/model_pengaturan.dart';
import '../model/model_transaksi.dart';
import 'util_keamanan.dart';

/// Layanan nyata untuk Kirim Struk Digital (Share PNG ke WhatsApp/dll)
/// dan Cetak Struk Thermal Bluetooth ESC/POS (58mm & 80mm).
class LayananStruk {
  LayananStruk._();

  static final LayananStruk instansi = LayananStruk._();

  // =========================================================
  // KIRIM STRUK DIGITAL (GAMBAR PNG VIA SHARE_PLUS)
  // =========================================================

  /// Mengubah widget PratinjauStruk menjadi file PNG lalu membuka Share Sheet Android.
  Future<({bool sukses, String pesan})> bagikanStrukGambar({
    required GlobalKey kunciRepaint,
    required String nomorStruk,
    required String namaBrand,
  }) async {
    try {
      final konteks = kunciRepaint.currentContext;
      if (konteks == null) {
        return (
          sukses: false,
          pesan: 'Tampilan struk belum siap. Coba lagi sesaat.',
        );
      }
      final boundary = konteks.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) {
        return (
          sukses: false,
          pesan: 'Gagal menangkap tampilan struk.',
        );
      }

      final gambar = await boundary.toImage(pixelRatio: 2.5);
      final byteData = await gambar.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        return (sukses: false, pesan: 'Gagal merender gambar struk.');
      }

      final bytes = byteData.buffer.asUint8List();
      final namaFile =
          'struk_${nomorStruk.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_')}.png';
      final fileTemp = File('${Directory.systemTemp.path}/$namaFile');
      await fileTemp.writeAsBytes(bytes, flush: true);

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(fileTemp.path, mimeType: 'image/png', name: namaFile)],
          text: 'Struk Pembelian $namaBrand • $nomorStruk',
        ),
      );
      return (sukses: true, pesan: 'Struk digital siap dibagikan.');
    } catch (e) {
      return (sukses: false, pesan: 'Gagal membagikan struk: $e');
    }
  }

  // =========================================================
  // PRINTER THERMAL BLUETOOTH (ESC/POS)
  // =========================================================

  Future<bool> mintaIzinBluetooth() async {
    if (!Platform.isAndroid) return true;
    final hasil = await [
      Permission.bluetoothConnect,
      Permission.bluetoothScan,
    ].request();
    final connectOk = hasil[Permission.bluetoothConnect]?.isGranted ?? true;
    final scanOk = hasil[Permission.bluetoothScan]?.isGranted ?? true;
    return connectOk || scanOk || await PrintBluetoothThermal.isPermissionBluetoothGranted;
  }

  Future<List<BluetoothInfo>> ambilDaftarPrinterPaired() async {
    final izin = await mintaIzinBluetooth();
    if (!izin) return [];
    final aktif = await PrintBluetoothThermal.bluetoothEnabled;
    if (!aktif) return [];
    return PrintBluetoothThermal.pairedBluetooths;
  }

  Future<({bool sukses, String pesan})> sambungkanPrinter(
    String macAddress,
  ) async {
    if (macAddress.trim().isEmpty) {
      return (sukses: false, pesan: 'Alamat MAC printer tidak valid.');
    }
    final izin = await mintaIzinBluetooth();
    if (!izin) {
      return (
        sukses: false,
        pesan: 'Izin Bluetooth ditolak. Aktifkan izin Perangkat Sekitar di Pengaturan HP.',
      );
    }
    final aktif = await PrintBluetoothThermal.bluetoothEnabled;
    if (!aktif) {
      return (sukses: false, pesan: 'Aktifkan Bluetooth di HP terlebih dahulu.');
    }
    final terhubung = await PrintBluetoothThermal.connect(
      macPrinterAddress: macAddress.trim(),
    );
    return (
      sukses: terhubung,
      pesan: terhubung
          ? 'Berhasil terhubung ke printer Bluetooth.'
          : 'Gagal terhubung. Pastikan printer menyala & sudah di-pair di Bluetooth Android.',
    );
  }

  /// Mengambil MAC address tersimpan dari format "NamaPrinter|AA:BB:CC:DD:EE:FF".
  String? ekstrakMacPrinter(String nilaiTersimpan) {
    final bagian = nilaiTersimpan.split('|');
    if (bagian.length >= 2 && bagian.last.contains(':')) {
      return bagian.last.trim();
    }
    return null;
  }

  String ekstrakNamaPrinter(String nilaiTersimpan) {
    if (nilaiTersimpan.trim().isEmpty) return '';
    return nilaiTersimpan.split('|').first.trim();
  }

  Future<({bool sukses, String pesan})> cetakTestPrint({
    required PengaturanStruk pengaturan,
    required String namaBrand,
    required Cabang cabang,
  }) async {
    final siap = await _pastikanTerhubung(pengaturan.namaPrinterTerakhir);
    if (!siap.sukses) return siap;

    final lebar = pengaturan.ukuranKertas == '80mm' ? 48 : 32;
    final bytes = <int>[
      ..._escInit(),
      ..._escAlignCenter(),
      ..._escBold(true),
      ..._escTeks('${namaBrand.toUpperCase()}\n'),
      ..._escBold(false),
      ..._escTeks('${cabang.nama}\n'),
      ..._escTeks('${'-' * lebar}\n'),
      ..._escTeks('TEST PRINT BERHASIL\n'),
      ..._escTeks('Kertas: ${pengaturan.ukuranKertas}\n'),
      ..._escTeks('${UtilKeamanan.formatWaktu(DateTime.now().toIso8601String())}\n'),
      ..._escTeks('${'-' * lebar}\n\n\n'),
    ];

    final ok = await PrintBluetoothThermal.writeBytes(bytes);
    return (
      sukses: ok,
      pesan: ok
          ? 'Test Print berhasil dikirim ke printer.'
          : 'Gagal mengirim data ke printer Bluetooth.',
    );
  }

  Future<({bool sukses, String pesan})> cetakStrukTransaksi({
    required Transaksi transaksi,
    required PengaturanStruk pengaturan,
    required String namaBrand,
    required Cabang cabang,
  }) async {
    final siap = await _pastikanTerhubung(pengaturan.namaPrinterTerakhir);
    if (!siap.sukses) return siap;

    final lebar = pengaturan.ukuranKertas == '80mm' ? 48 : 32;
    final garis = '${'-' * lebar}\n';
    final bytes = <int>[
      ..._escInit(),
      ..._escAlignCenter(),
      ..._escBold(true),
      ..._escTeks('${namaBrand.toUpperCase()}\n'),
      ..._escBold(false),
      if (pengaturan.tampilAlamat) ...[
        ..._escTeks('${cabang.nama}\n'),
        if (cabang.alamat.isNotEmpty) ..._escTeks('${cabang.alamat}\n'),
      ],
      if (pengaturan.tampilTelepon && cabang.telepon.isNotEmpty)
        ..._escTeks('Telp: ${cabang.telepon}\n'),
      ..._escTeks(garis),
      ..._escAlignLeft(),
      ..._escBaris('No. Struk', transaksi.nomorStruk, lebar),
      ..._escBaris(
        'Tanggal',
        UtilKeamanan.formatWaktu(transaksi.dibuatPada),
        lebar,
      ),
      if (pengaturan.tampilNamaKasir)
        ..._escBaris('Kasir', transaksi.namaKasir, lebar),
      ..._escTeks(garis),
      for (final item in transaksi.daftarItem) ...[
        ..._escBold(true),
        ..._escTeks('${item.namaProduk}\n'),
        ..._escBold(false),
        if (item.varianTerpilih.isNotEmpty)
          ..._escTeks('  + ${item.ringkasanVarian}\n'),
        ..._escBaris(
          '  ${item.jumlah} x ${UtilKeamanan.formatRupiah(item.hargaPerItem)}',
          UtilKeamanan.formatRupiah(item.subtotal),
          lebar,
        ),
      ],
      ..._escTeks(garis),
      ..._escBaris(
        'Subtotal',
        UtilKeamanan.formatRupiah(transaksi.subtotal),
        lebar,
      ),
      if (transaksi.potonganDiskon > 0)
        ..._escBaris(
          'Diskon',
          '-${UtilKeamanan.formatRupiah(transaksi.potonganDiskon)}',
          lebar,
        ),
      ..._escBold(true),
      ..._escBaris(
        'TOTAL',
        UtilKeamanan.formatRupiah(transaksi.totalBayar),
        lebar,
      ),
      ..._escBold(false),
      ..._escBaris('Metode', transaksi.metodeBayar.toUpperCase(), lebar),
      if (transaksi.metodeBayar == 'tunai') ...[
        ..._escBaris(
          'Tunai',
          UtilKeamanan.formatRupiah(transaksi.uangDiterima),
          lebar,
        ),
        ..._escBaris(
          'Kembalian',
          UtilKeamanan.formatRupiah(transaksi.kembalian),
          lebar,
        ),
      ],
      if (pengaturan.tampilFooter &&
          pengaturan.pesanFooter.trim().isNotEmpty) ...[
        ..._escTeks(garis),
        ..._escAlignCenter(),
        ..._escTeks('${pengaturan.pesanFooter.trim()}\n'),
      ],
      ..._escTeks('\n\n\n'),
    ];

    final ok = await PrintBluetoothThermal.writeBytes(bytes);
    return (
      sukses: ok,
      pesan: ok
          ? 'Struk ${transaksi.nomorStruk} berhasil dicetak.'
          : 'Gagal mencetak. Periksa koneksi & kertas printer Bluetooth.',
    );
  }

  Future<({bool sukses, String pesan})> _pastikanTerhubung(
    String nilaiPrinterTersimpan,
  ) async {
    final sudahTerhubung = await PrintBluetoothThermal.connectionStatus;
    if (sudahTerhubung) {
      return (sukses: true, pesan: 'Terhubung');
    }

    final mac = ekstrakMacPrinter(nilaiPrinterTersimpan);
    if (mac == null) {
      return (
        sukses: false,
        pesan:
            'Printer Bluetooth belum dipilih. Hubungkan printer di menu Struk & Cetak terlebih dahulu.',
      );
    }
    return sambungkanPrinter(mac);
  }

  List<int> _escInit() => [0x1B, 0x40];
  List<int> _escAlignLeft() => [0x1B, 0x61, 0x00];
  List<int> _escAlignCenter() => [0x1B, 0x61, 0x01];
  List<int> _escBold(bool aktif) => [0x1B, 0x45, aktif ? 0x01 : 0x00];
  List<int> _escTeks(String teks) => latin1.encode(
        teks.replaceAll(RegExp(r'[^\x0A\x20-\x7E]'), ' '),
      );

  List<int> _escBaris(String kiri, String kanan, int lebar) {
    final spasi = lebar - kiri.length - kanan.length;
    if (spasi >= 1) {
      return _escTeks('$kiri${' ' * spasi}$kanan\n');
    }
    final potongKiri =
        kiri.substring(0, (lebar - kanan.length - 1).clamp(1, kiri.length));
    return _escTeks('$potongKiri $kanan\n');
  }
}
