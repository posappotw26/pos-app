import 'package:flutter/material.dart';

import '../../backend/layanan/util_keamanan.dart';
import '../../backend/model/model_pengaturan.dart';
import '../../config/tema_aplikasi.dart';

/// Kartu satu item Notifikasi dengan ikon & warna per tipe,
/// penanda belum dibaca, dan waktu relatif ("5 menit lalu").
class KartuNotifikasi extends StatelessWidget {
  const KartuNotifikasi({
    super.key,
    required this.notif,
    this.saatKirimKode,
    this.modePilih = false,
    this.terpilih = false,
    this.saatTekan,
    this.saatTekanLama,
  });

  final NotifikasiApp notif;
  final VoidCallback? saatKirimKode;
  final bool modePilih;
  final bool terpilih;
  final VoidCallback? saatTekan;
  final VoidCallback? saatTekanLama;

  (IconData, Color, String) get _gayaTipe {
    switch (notif.tipe) {
      case 'transaksi':
        return (
          Icons.receipt_long_rounded,
          TemaAplikasi.hijauSukses,
          'Transaksi',
        );
      case 'minta_kode':
        return (
          Icons.vpn_key_outlined,
          TemaAplikasi.oranyePeringatan,
          'Permintaan Kode',
        );
      case 'peringatan':
        return (
          Icons.warning_amber_rounded,
          TemaAplikasi.merahBahaya,
          'Peringatan',
        );
      default:
        return (
          Icons.notifications_none_rounded,
          TemaAplikasi.biruUtama,
          'Info',
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final temaGelap = Theme.of(context).brightness == Brightness.dark;
    final teksSekunder = temaGelap
        ? TemaAplikasi.teksSekunderGelap
        : TemaAplikasi.teksSekunderTerang;
    final (ikon, warna, labelTipe) = _gayaTipe;

    return GestureDetector(
      onLongPress: saatTekanLama,
      onTap: saatTekan,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: terpilih
              ? (temaGelap
                  ? const Color(0xFF1E3A5F).withValues(alpha: 0.45)
                  : TemaAplikasi.biruMuda)
              : (temaGelap ? TemaAplikasi.permukaanGelap : Colors.white),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: terpilih
                ? TemaAplikasi.biruUtama
                : (notif.sudahDibaca
                    ? (temaGelap
                        ? TemaAplikasi.garisGelap
                        : TemaAplikasi.garisTerang)
                    : warna.withValues(alpha: 0.55)),
            width: terpilih ? 1.8 : (notif.sudahDibaca ? 1 : 1.4),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (modePilih) ...[
              Padding(
                padding: const EdgeInsets.only(top: 8, right: 10),
                child: Icon(
                  terpilih
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  size: 22,
                  color: terpilih ? TemaAplikasi.biruUtama : teksSekunder,
                ),
              ),
            ],
            Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: warna.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: Icon(ikon, size: 20, color: warna),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        notif.judul,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: notif.sudahDibaca
                              ? FontWeight.w700
                              : FontWeight.w800,
                        ),
                      ),
                    ),
                    if (!notif.sudahDibaca)
                      Container(
                        width: 9,
                        height: 9,
                        margin: const EdgeInsets.only(left: 8),
                        decoration: BoxDecoration(
                          color: warna,
                          shape: BoxShape.circle,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  notif.pesan,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.4,
                    color: teksSekunder,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: warna.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        labelTipe,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: warna,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      Icons.schedule_rounded,
                      size: 12,
                      color: teksSekunder,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      UtilKeamanan.formatWaktuRelatif(notif.dibuatPada),
                      style: TextStyle(fontSize: 11, color: teksSekunder),
                    ),
                  ],
                ),
                if (!modePilih &&
                    notif.tipe == 'minta_kode' &&
                    saatKirimKode != null) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 36,
                    child: FilledButton.icon(
                      onPressed: saatKirimKode,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 36),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        textStyle: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      icon: const Icon(Icons.send_rounded, size: 15),
                      label: const Text('Kirim Ulang Kode'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
      ),
    );
  }
}

/// Header ringkas untuk daftar notifikasi: jumlah belum dibaca & total.
class HeaderNotifikasi extends StatelessWidget {
  const HeaderNotifikasi({
    super.key,
    required this.jumlahBelumDibaca,
    required this.total,
  });

  final int jumlahBelumDibaca;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          jumlahBelumDibaca > 0
              ? Icons.mark_email_unread_rounded
              : Icons.mark_email_read_rounded,
          size: 18,
          color: jumlahBelumDibaca > 0
              ? TemaAplikasi.biruUtama
              : TemaAplikasi.hijauSukses,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            jumlahBelumDibaca > 0
                ? '$jumlahBelumDibaca belum dibaca • $total notifikasi'
                : 'Semua $total notifikasi sudah dibaca',
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}
