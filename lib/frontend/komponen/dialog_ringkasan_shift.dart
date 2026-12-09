import 'package:flutter/material.dart';

import '../../backend/layanan/layanan_kasir.dart';
import '../../backend/layanan/util_keamanan.dart';
import '../../backend/model/model_transaksi.dart';
import '../../config/tema_aplikasi.dart';

/// Dialog ulasan ringkasan shift sebelum kasir (Staff/Owner) mengakhiri sesi.
/// Mengembalikan `true` jika pengguna menekan tombol OK untuk mengakhiri shift.
Future<bool> tampilkanDialogRingkasanShift({
  required BuildContext context,
  required ShiftKasir shift,
  required RingkasanShift ringkasan,
  bool adalahStaff = false,
}) async {
  final lokal = DateTime.tryParse(shift.waktuMulai)?.toLocal();
  final jamMulai = lokal != null
      ? '${lokal.hour.toString().padLeft(2, '0')}:${lokal.minute.toString().padLeft(2, '0')}'
      : '-';

  final konfirmasi = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) {
      final temaGelap = Theme.of(ctx).brightness == Brightness.dark;
      final warnaSekunder = temaGelap
          ? TemaAplikasi.teksSekunderGelap
          : TemaAplikasi.teksSekunderTerang;
      final warnaGaris =
          temaGelap ? TemaAplikasi.garisGelap : TemaAplikasi.garisTerang;

      Widget barisInfo(String label, String nilai, {bool tebal = false}) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: warnaSekunder,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  nilai,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: tebal ? FontWeight.w800 : FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        );
      }

      return AlertDialog(
        title: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: TemaAplikasi.biruUtama.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.receipt_long_rounded,
                color: TemaAplikasi.biruUtama,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Ringkasan Shift',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                  Text(
                    '${shift.namaKasir} • Mulai $jamMulai',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: warnaSekunder,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: temaGelap
                      ? TemaAplikasi.biruUtama.withValues(alpha: 0.14)
                      : TemaAplikasi.biruMuda,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: TemaAplikasi.biruUtama.withValues(alpha: 0.28),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Total Omset Shift',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: warnaSekunder,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      UtilKeamanan.formatRupiah(ringkasan.totalOmset),
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: TemaAplikasi.biruUtama,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              barisInfo(
                'Jumlah Transaksi',
                '${ringkasan.jumlahTransaksi} transaksi',
                tebal: true,
              ),
              barisInfo(
                'Item Terjual',
                '${ringkasan.totalItemTerjual} item',
                tebal: true,
              ),
              Divider(height: 18, color: warnaGaris),
              barisInfo(
                'Pembayaran Tunai',
                UtilKeamanan.formatRupiah(ringkasan.omsetTunai),
              ),
              barisInfo(
                'Pembayaran QRIS',
                UtilKeamanan.formatRupiah(ringkasan.omsetQris),
              ),
              if (adalahStaff) ...[
                const SizedBox(height: 10),
                Text(
                  'Tekan OK untuk mengakhiri shift dan mengunci layar kasir.',
                  style: TextStyle(
                    fontSize: 12,
                    color: warnaSekunder,
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () async {
              final yakin = await showDialog<bool>(
                context: ctx,
                builder: (cCtx) => AlertDialog(
                  title: const Text('Konfirmasi Akhiri Shift'),
                  content: Text(
                    adalahStaff
                        ? 'Apakah Anda yakin ingin mengakhiri shift sekarang? Layar kasir akan dikunci kembali.'
                        : 'Apakah Anda yakin ingin mengakhiri shift sekarang?',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(cCtx, false),
                      child: const Text('Batal'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(cCtx, true),
                      style: FilledButton.styleFrom(
                        backgroundColor: TemaAplikasi.merahBahaya,
                      ),
                      child: const Text('Ya, Akhiri Shift'),
                    ),
                  ],
                ),
              );
              if (yakin == true && ctx.mounted) {
                Navigator.pop(ctx, true);
              }
            },
            child: const Text('OK, Akhiri Shift'),
          ),
        ],
      );
    },
  );

  return konfirmasi == true;
}
