import 'package:flutter/material.dart';

/// Wadah perpindahan tab yang menjaga state setiap tab tetap hidup
/// tanpa efek berbayang / menumpuk (ghosting) saat berpindah antar tab.
class TumpukanTab extends StatelessWidget {
  const TumpukanTab({
    super.key,
    required this.indeks,
    required this.anak,
  });

  final int indeks;
  final List<Widget> anak;

  @override
  Widget build(BuildContext context) {
    return IndexedStack(
      index: indeks,
      children: anak,
    );
  }
}
