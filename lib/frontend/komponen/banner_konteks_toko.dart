import 'package:flutter/material.dart';

import '../../config/tema_aplikasi.dart';

/// Penanda konteks Brand & Cabang di bagian paling atas konten halaman fitur.
/// Memudahkan Owner/Staff memastikan sedang berada di Brand & Cabang mana
/// tanpa perlu kembali ke halaman depan.
class BannerKonteksToko extends StatelessWidget {
  const BannerKonteksToko({
    super.key,
    required this.namaBrand,
    this.namaCabang,
    this.margin = const EdgeInsets.only(bottom: 14),
  });

  final String namaBrand;
  final String? namaCabang;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    final temaGelap = Theme.of(context).brightness == Brightness.dark;
    final teksLokasi = (namaCabang != null && namaCabang!.trim().isNotEmpty)
        ? '$namaBrand • $namaCabang'
        : namaBrand;

    return Container(
      margin: margin,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: temaGelap
            ? const Color(0xFF17253B)
            : TemaAplikasi.biruMuda,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: temaGelap
              ? TemaAplikasi.biruAksen.withValues(alpha: 0.28)
              : TemaAplikasi.biruUtama.withValues(alpha: 0.18),
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.storefront_outlined,
            size: 17,
            color: temaGelap
                ? const Color(0xFF60A5FA)
                : TemaAplikasi.biruUtama,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              teksLokasi,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: temaGelap
                    ? const Color(0xFFBFDBFE)
                    : TemaAplikasi.biruTua,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
