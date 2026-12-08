import 'package:flutter/material.dart';

/// Palet warna dan tema aplikasi POS App.
/// Mengutamakan kontras tinggi dengan dominasi Putih & Biru.
class TemaAplikasi {
  TemaAplikasi._();

  // Warna utama (Putih & Biru kontras tinggi)
  static const Color biruUtama = Color(0xFF1565C0);
  static const Color biruTua = Color(0xFF0D47A1);
  static const Color biruMuda = Color(0xFFE3F2FD);
  static const Color biruAksen = Color(0xFF1E88E5);

  static const Color latarTerang = Colors.white;
  static const Color permukaanTerang = Colors.white;
  static const Color garisTerang = Color(0xFFBFDBFE);
  static const Color teksUtamaTerang = Color(0xFF0F172A);
  static const Color teksSekunderTerang = Color(0xFF475569);

  static const Color latarGelap = Color(0xFF0B1220);
  static const Color permukaanGelap = Color(0xFF131F33);
  static const Color garisGelap = Color(0xFF243652);
  static const Color teksUtamaGelap = Color(0xFFF8FAFC);
  static const Color teksSekunderGelap = Color(0xFF94A3B8);

  static const Color merahBahaya = Color(0xFFC62828);
  static const Color hijauSukses = Color(0xFF2E7D32);
  static const Color oranyePeringatan = Color(0xFFEF6C00);

  /// Notifier global untuk mengatur mode tema (Terang, Gelap, Ikuti Sistem).
  static final ValueNotifier<ThemeMode> pengaturTema =
      ValueNotifier<ThemeMode>(ThemeMode.system);

  static ThemeMode konversiDariTeks(String? nilai) {
    switch (nilai) {
      case 'terang':
        return ThemeMode.light;
      case 'gelap':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  static String konversiKeTeks(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'terang';
      case ThemeMode.dark:
        return 'gelap';
      case ThemeMode.system:
        return 'sistem';
    }
  }

  static ThemeData temaTerang() {
    final skemaWarna = ColorScheme.fromSeed(
      seedColor: biruUtama,
      brightness: Brightness.light,
      primary: biruUtama,
      onPrimary: Colors.white,
      secondary: biruAksen,
      onSecondary: Colors.white,
      surface: permukaanTerang,
      onSurface: teksUtamaTerang,
      error: merahBahaya,
      onError: Colors.white,
      outline: garisTerang,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: skemaWarna,
      scaffoldBackgroundColor: latarTerang,
      // Transisi halaman seragam: fade-forward mulus di semua platform.
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: <TargetPlatform, PageTransitionsBuilder>{
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.macOS: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
        },
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: permukaanTerang,
        foregroundColor: teksUtamaTerang,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: permukaanTerang,
        elevation: 2,
        shadowColor: biruUtama.withValues(alpha: 0.12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: garisTerang, width: 1.4),
        ),
        margin: EdgeInsets.zero,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: biruUtama,
          foregroundColor: Colors.white,
          minimumSize: const Size(double.infinity, 52),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: biruUtama,
          minimumSize: const Size(double.infinity, 52),
          side: const BorderSide(color: biruUtama, width: 1.4),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: permukaanTerang,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: garisTerang, width: 1.2),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: garisTerang, width: 1.2),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: biruUtama, width: 1.8),
        ),
      ),
    );
  }

  static ThemeData temaGelap() {
    final skemaWarna = ColorScheme.fromSeed(
      seedColor: biruAksen,
      brightness: Brightness.dark,
      primary: const Color(0xFF60A5FA),
      onPrimary: const Color(0xFF0A192F),
      secondary: biruAksen,
      onSecondary: Colors.white,
      surface: permukaanGelap,
      onSurface: teksUtamaGelap,
      error: const Color(0xFFEF5350),
      onError: Colors.white,
      outline: garisGelap,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: skemaWarna,
      scaffoldBackgroundColor: latarGelap,
      // Transisi halaman seragam: fade-forward mulus di semua platform.
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: <TargetPlatform, PageTransitionsBuilder>{
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.macOS: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
        },
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: permukaanGelap,
        foregroundColor: teksUtamaGelap,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: permukaanGelap,
        elevation: 2,
        shadowColor: Colors.black.withValues(alpha: 0.3),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: garisGelap, width: 1.2),
        ),
        margin: EdgeInsets.zero,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF2563EB),
          foregroundColor: Colors.white,
          minimumSize: const Size(double.infinity, 52),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: const Color(0xFF60A5FA),
          minimumSize: const Size(double.infinity, 52),
          side: const BorderSide(color: Color(0xFF60A5FA), width: 1.4),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: permukaanGelap,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: garisGelap, width: 1.2),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: garisGelap, width: 1.2),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF60A5FA), width: 1.8),
        ),
      ),
    );
  }
}
