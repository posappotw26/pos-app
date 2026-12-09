import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../config/tema_aplikasi.dart';

/// Tipe semantik popup notifikasi atas.
enum TipePopup { info, sukses, peringatan, gagal }

class _ItemPopup {
  _ItemPopup({
    required this.id,
    required this.pesan,
    required this.tipe,
  });

  final int id;
  final String pesan;
  final TipePopup tipe;
  Timer? timer;
}

/// Sistem notifikasi popup dari atas layar bergaya Flat Design 2.0 (adaptif tema).
/// - Anti-duplikat: pesan yang sama tidak ditumpuk berulang.
/// - Penanganan bersamaan: maksimal 3 kartu bertumpuk rapi dari atas; jika masuk ke-4,
///   kartu terlama otomatis disingkirkan agar layar tetap lega.
/// - Bisa digeser ke atas (swipe up) atau ketuk tombol × untuk menutup cepat.
class NotifikasiPopup {
  NotifikasiPopup._();

  static const int _maksTampil = 3;
  static int _penghitungId = 0;
  static final ValueNotifier<List<_ItemPopup>> _daftar =
      ValueNotifier<List<_ItemPopup>>([]);

  /// Menampilkan popup dari atas layar.
  /// Jika [tipe] tidak diisi, warna & ikon dideteksi otomatis dari isi pesan.
  static void tampilkan(
    BuildContext context,
    String pesan, {
    TipePopup? tipe,
    Duration durasi = const Duration(seconds: 3),
  }) {
    tampilkanGlobal(pesan, tipe: tipe, durasi: durasi);
  }

  /// Menampilkan popup tanpa perlu BuildContext (didukung oleh [WadahNotifikasiPopup]).
  static void tampilkanGlobal(
    String pesan, {
    TipePopup? tipe,
    Duration durasi = const Duration(seconds: 3),
  }) {
    final teks = pesan.trim();
    if (teks.isEmpty) return;

    final tipeFinal = tipe ?? _deteksiTipe(teks);
    final sekarang = List<_ItemPopup>.from(_daftar.value);

    // Anti-duplikat: jika pesan sama persis sudah tampil, perbarui durasinya saja.
    final idxDuplikat = sekarang.indexWhere((e) => e.pesan == teks);
    if (idxDuplikat != -1) {
      final lama = sekarang.removeAt(idxDuplikat);
      lama.timer?.cancel();
      sekarang.insert(0, lama);
      _jadwalkanTutup(lama, durasi);
      _daftar.value = sekarang;
      return;
    }

    // Jika sudah ada 3 popup bersamaan, singkirkan yang paling lama.
    while (sekarang.length >= _maksTampil) {
      final terlama = sekarang.removeLast();
      terlama.timer?.cancel();
    }

    final item = _ItemPopup(
      id: ++_penghitungId,
      pesan: teks,
      tipe: tipeFinal,
    );

    // Tambah jeda sedikit (400ms per tumpukan) agar user sempat membaca semua popup.
    final durasiEfektif = durasi + Duration(milliseconds: sekarang.length * 400);
    _jadwalkanTutup(item, durasiEfektif);

    sekarang.insert(0, item);
    _daftar.value = sekarang;
    HapticFeedback.lightImpact();
  }

  static void tutup(int id) {
    final sekarang = List<_ItemPopup>.from(_daftar.value);
    final idx = sekarang.indexWhere((e) => e.id == id);
    if (idx == -1) return;
    sekarang[idx].timer?.cancel();
    sekarang.removeAt(idx);
    _daftar.value = sekarang;
  }

  static void tutupSemua() {
    for (final item in _daftar.value) {
      item.timer?.cancel();
    }
    _daftar.value = [];
  }

  static void _jadwalkanTutup(_ItemPopup item, Duration durasi) {
    item.timer?.cancel();
    item.timer = Timer(durasi, () => tutup(item.id));
  }

  static TipePopup _deteksiTipe(String pesan) {
    final lower = pesan.toLowerCase();
    if (lower.contains('gagal') ||
        lower.contains('error') ||
        lower.contains('salah') ||
        lower.contains('penuh') ||
        lower.contains('tidak ditemukan') ||
        lower.contains('tidak bisa') ||
        lower.contains('tidak cocok') ||
        lower.contains('wajib') ||
        lower.contains('dibatalkan') ||
        lower.contains('dihapus') ||
        lower.contains('void')) {
      return TipePopup.gagal;
    }
    if (lower.contains('offline') ||
        lower.contains('peringatan') ||
        lower.contains('jeda') ||
        lower.contains('belum tersinkron') ||
        lower.contains('nonaktif') ||
        lower.contains('terkunci') ||
        lower.contains('habis')) {
      return TipePopup.peringatan;
    }
    if (lower.contains('berhasil') ||
        lower.contains('disimpan') ||
        lower.contains('disalin') ||
        lower.contains('selesai') ||
        lower.contains('dimulai') ||
        lower.contains('diperbarui') ||
        lower.contains('terkirim') ||
        lower.contains('ditambahkan') ||
        lower.contains('tersinkron') ||
        lower.contains('aktif')) {
      return TipePopup.sukses;
    }
    return TipePopup.info;
  }
}

/// Wadah overlay global di [MaterialApp.builder] yang menampilkan tumpukan
/// popup notifikasi dari bagian atas layar (selalu di atas halaman & dialog).
class WadahNotifikasiPopup extends StatelessWidget {
  const WadahNotifikasiPopup({super.key, required this.anak});

  final Widget anak;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        anak,
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: ValueListenableBuilder<List<_ItemPopup>>(
                    valueListenable: NotifikasiPopup._daftar,
                    builder: (context, daftar, _) {
                      if (daftar.isEmpty) return const SizedBox.shrink();
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (int i = 0; i < daftar.length; i++)
                            Padding(
                              key: ValueKey(daftar[i].id),
                              padding: EdgeInsets.only(
                                bottom: i < daftar.length - 1 ? 8 : 0,
                              ),
                              child: _KartuPopup(item: daftar[i]),
                            ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _KartuPopup extends StatelessWidget {
  const _KartuPopup({required this.item});

  final _ItemPopup item;

  @override
  Widget build(BuildContext context) {
    final temaGelap = Theme.of(context).brightness == Brightness.dark;

    final (Color warnaAksen, IconData ikon) = switch (item.tipe) {
      TipePopup.sukses => (
          TemaAplikasi.hijauSukses,
          Icons.check_circle_rounded,
        ),
      TipePopup.gagal => (
          TemaAplikasi.merahBahaya,
          Icons.error_rounded,
        ),
      TipePopup.peringatan => (
          TemaAplikasi.oranyePeringatan,
          Icons.warning_amber_rounded,
        ),
      TipePopup.info => (
          temaGelap ? const Color(0xFF60A5FA) : TemaAplikasi.biruUtama,
          Icons.info_rounded,
        ),
    };

    final warnaLatar = temaGelap
        ? TemaAplikasi.permukaanGelap
        : TemaAplikasi.permukaanTerang;
    final warnaGaris =
        temaGelap ? TemaAplikasi.garisGelap : TemaAplikasi.garisTerang;
    final warnaTeks = temaGelap
        ? TemaAplikasi.teksUtamaGelap
        : TemaAplikasi.teksUtamaTerang;
    final warnaTutup = temaGelap
        ? TemaAplikasi.teksSekunderGelap
        : TemaAplikasi.teksSekunderTerang;

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) {
        return Transform.translate(
          offset: Offset(0, -18 * (1 - t)),
          child: Opacity(opacity: t, child: child),
        );
      },
      child: Dismissible(
        key: ValueKey('dismiss_${item.id}'),
        direction: DismissDirection.up,
        onDismissed: (_) => NotifikasiPopup.tutup(item.id),
        child: Material(
          color: Colors.transparent,
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: warnaLatar,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: warnaGaris, width: 1),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: temaGelap ? 0.45 : 0.10),
                  offset: const Offset(0, 6),
                  blurRadius: 18,
                  spreadRadius: -2,
                ),
              ],
            ),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Garis aksen semantik di sisi kiri
                  Container(width: 4, color: warnaAksen),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 11, 6, 11),
                      child: Row(
                        children: [
                          Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: warnaAksen.withValues(alpha: 0.14),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(ikon, color: warnaAksen, size: 17),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              item.pesan,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: warnaTeks,
                                fontSize: 13,
                                height: 1.35,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          InkWell(
                            onTap: () => NotifikasiPopup.tutup(item.id),
                            borderRadius: BorderRadius.circular(8),
                            child: Padding(
                              padding: const EdgeInsets.all(6),
                              child: Icon(
                                Icons.close_rounded,
                                size: 16,
                                color: warnaTutup,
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
          ),
        ),
      ),
    );
  }
}
