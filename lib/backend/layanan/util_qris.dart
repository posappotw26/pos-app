import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// Utilitas kompresi gambar lokal:
/// - Mengompres gambar QRIS Statis dari galeri menjadi Base64 ringan (bebas tanpa syarat).
/// - Mengompres foto produk untuk SQLite & Supabase.
class UtilQris {
  UtilQris._();

  /// Mengompres foto produk dari galeri menjadi JPEG Base64 ringan (~10-20 KB) untuk SQLite & Supabase.
  static Future<String?> kompresFotoProdukBase64(String pathGambar) async {
    try {
      final bytes = await File(pathGambar).readAsBytes();
      return await compute(_prosesKompresFoto, bytes);
    } catch (_) {
      return null;
    }
  }

  /// Mengompres gambar QRIS Statis dari galeri agar tetap tajam namun ringan (~40-80 KB).
  /// Disimpan dengan awalan "IMG_BASE64:" agar langsung dirender sebagai gambar biasa.
  static Future<String?> kompresGambarQrisStatis(String pathGambar) async {
    try {
      final bytes = await File(pathGambar).readAsBytes();
      final hasil = await compute(_prosesKompresQris, bytes);
      return hasil == null ? null : 'IMG_BASE64:$hasil';
    } catch (_) {
      return null;
    }
  }

  /// Menandakan apakah data QRIS cabang disimpan dalam bentuk gambar statis terkompresi.
  static bool apakahGambarQris(String payload) =>
      payload.startsWith('IMG_BASE64:') && payload.length > 20;

  static String ekstrakBase64GambarQris(String payload) =>
      payload.replaceFirst('IMG_BASE64:', '');
}

/// Fungsi top-level untuk mengompres foto produk ke kotak 240x240 JPEG kualitas 72.
String? _prosesKompresFoto(Uint8List bytes) {
  final asli = img.decodeImage(bytes);
  if (asli == null) return null;
  final sisi = asli.width < asli.height ? asli.width : asli.height;
  final potong = img.copyCrop(
    asli,
    x: ((asli.width - sisi) / 2).round(),
    y: ((asli.height - sisi) / 2).round(),
    width: sisi,
    height: sisi,
  );
  final kecil = img.copyResize(potong, width: 240, height: 240);
  final jpg = img.encodeJpg(kecil, quality: 72);
  return base64Encode(jpg);
}

/// Mengompres gambar QRIS statis maksimal lebar 720px agar tajam & ringan.
String? _prosesKompresQris(Uint8List bytes) {
  final asli = img.decodeImage(bytes);
  if (asli == null) return null;
  final kecil = asli.width > 720 ? img.copyResize(asli, width: 720) : asli;
  final jpg = img.encodeJpg(kecil, quality: 82);
  return base64Encode(jpg);
}
