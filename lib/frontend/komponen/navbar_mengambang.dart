import 'package:flutter/material.dart';

import '../../config/tema_aplikasi.dart';

/// Floating Bottom Navigation Bar dengan sudut membulat & margin luar.
/// Urutan tetap 3 tab: 0 = Mesin Kasir, 1 = Home (Default), 2 = Akun.
class NavbarMengambang extends StatelessWidget {
  const NavbarMengambang({
    super.key,
    required this.indeksAktif,
    required this.saatDipilih,
  });

  final int indeksAktif;
  final ValueChanged<int> saatDipilih;

  @override
  Widget build(BuildContext context) {
    final temaGelap = Theme.of(context).brightness == Brightness.dark;
    final latar = temaGelap
        ? TemaAplikasi.permukaanGelap
        : TemaAplikasi.permukaanTerang;
    final garis =
        temaGelap ? TemaAplikasi.garisGelap : TemaAplikasi.garisTerang;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              decoration: BoxDecoration(
                color: latar,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: garis, width: 1.3),
                boxShadow: [
                  BoxShadow(
                    color: temaGelap
                        ? Colors.black.withValues(alpha: 0.4)
                        : TemaAplikasi.biruTua.withValues(alpha: 0.14),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                children: [
                  _ItemNavbar(
                    ikon: Icons.point_of_sale_rounded,
                    label: 'Mesin Kasir',
                    aktif: indeksAktif == 0,
                    saatDitekan: () => saatDipilih(0),
                  ),
                  _ItemNavbar(
                    ikon: Icons.home_rounded,
                    label: 'Home',
                    aktif: indeksAktif == 1,
                    saatDitekan: () => saatDipilih(1),
                  ),
                  _ItemNavbar(
                    ikon: Icons.person_rounded,
                    label: 'Akun',
                    aktif: indeksAktif == 2,
                    saatDitekan: () => saatDipilih(2),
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

class _ItemNavbar extends StatelessWidget {
  const _ItemNavbar({
    required this.ikon,
    required this.label,
    required this.aktif,
    required this.saatDitekan,
  });

  final IconData ikon;
  final String label;
  final bool aktif;
  final VoidCallback saatDitekan;

  @override
  Widget build(BuildContext context) {
    final temaGelap = Theme.of(context).brightness == Brightness.dark;
    final warnaAktif =
        temaGelap ? const Color(0xFF60A5FA) : TemaAplikasi.biruUtama;
    final latarAktif = temaGelap
        ? const Color(0xFF1E3A5F)
        : TemaAplikasi.biruMuda;
    final warnaNonaktif = temaGelap
        ? TemaAplikasi.teksSekunderGelap
        : TemaAplikasi.teksSekunderTerang;

    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: saatDitekan,
          borderRadius: BorderRadius.circular(18),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
            decoration: BoxDecoration(
              color: aktif ? latarAktif : Colors.transparent,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  ikon,
                  size: 24,
                  color: aktif ? warnaAktif : warnaNonaktif,
                ),
                const SizedBox(height: 3),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: aktif ? FontWeight.w700 : FontWeight.w500,
                    color: aktif ? warnaAktif : warnaNonaktif,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
