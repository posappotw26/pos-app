import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../config/tema_aplikasi.dart';

/// Floating Bottom Navigation Bar bergaya Clean / Corporate Neo-Brutalism
/// dengan satu highlight aktif yang bergeser super mulus (tanpa efek berbayang).
/// Urutan tetap 3 tab: 0 = Kasir, 1 = Home (Default), 2 = Akun.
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

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Container(
              height: 66,
              padding: const EdgeInsets.all(5),
              decoration: TemaAplikasi.dekorasiBrutal(
                temaGelap: temaGelap,
                radius: 18,
                tebalGaris: 1,
                offsetBayangan: 6,
              ),
              child: LayoutBuilder(
                builder: (context, batas) {
                  final lebarItem = batas.maxWidth / 3;
                  final targetKiri = lebarItem * indeksAktif;

                  return RepaintBoundary(
                    child: Stack(
                      children: [
                        // Satu highlight solid Flat 2.0 yang bergeser mulus tanpa ghosting
                        AnimatedPositioned(
                          left: targetKiri,
                          top: 0,
                          bottom: 0,
                          width: lebarItem,
                          duration: const Duration(milliseconds: 280),
                          curve: Curves.fastOutSlowIn,
                          child: Container(
                            decoration: BoxDecoration(
                              color: TemaAplikasi.biruUtama,
                              borderRadius: BorderRadius.circular(13),
                            ),
                          ),
                        ),
                        Row(
                          children: [
                            _ItemNavbar(
                              ikon: Icons.point_of_sale_rounded,
                              label: 'Kasir',
                              aktif: indeksAktif == 0,
                              saatDitekan: () => saatDipilih(0),
                            ),
                            _ItemNavbar(
                              asetIkon: 'assets/logo/home (1).png',
                              label: 'Home',
                              aktif: indeksAktif == 1,
                              saatDitekan: () => saatDipilih(1),
                            ),
                            _ItemNavbar(
                              asetIkon: 'assets/logo/user.png',
                              label: 'Akun',
                              aktif: indeksAktif == 2,
                              saatDitekan: () => saatDipilih(2),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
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
    this.ikon,
    this.asetIkon,
    required this.label,
    required this.aktif,
    required this.saatDitekan,
  });

  final IconData? ikon;
  final String? asetIkon;
  final String label;
  final bool aktif;
  final VoidCallback saatDitekan;

  @override
  Widget build(BuildContext context) {
    final temaGelap = Theme.of(context).brightness == Brightness.dark;
    final warnaNonaktif = temaGelap
        ? TemaAplikasi.teksSekunderGelap
        : TemaAplikasi.teksSekunderTerang;
    final warnaTarget = aktif ? Colors.white : warnaNonaktif;

    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          if (!aktif) HapticFeedback.selectionClick();
          saatDitekan();
        },
        child: Center(
          child: TweenAnimationBuilder<Color?>(
            tween: ColorTween(end: warnaTarget),
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
            builder: (_, warna, _) {
              final c = warna ?? warnaTarget;
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (asetIkon != null)
                    Image.asset(
                      asetIkon!,
                      width: 21,
                      height: 21,
                      color: c,
                      colorBlendMode: BlendMode.srcIn,
                    )
                  else
                    Icon(ikon, size: 22, color: c),
                  const SizedBox(height: 2),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: aktif ? FontWeight.w800 : FontWeight.w600,
                      color: c,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
