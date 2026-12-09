import 'package:flutter/material.dart';

/// Palet warna & tema Flat Design 2.0 untuk OPOS.
/// Ciri khas: permukaan bersih & lapang, garis tepi tipis halus, bayangan lembut
/// bernuansa kedalaman (subtle elevation), sudut membulat modern, dan aksen Biru Cerah.
class TemaAplikasi {
  TemaAplikasi._();

  // Palet Flat Design 2.0
  static const Color biruUtama = Color(0xFF2563EB);
  static const Color biruTua = Color(0xFF1E40AF);
  static const Color biruMuda = Color(0xFFEFF6FF);
  static const Color biruAksen = Color(0xFF3B82F6);

  // Light mode
  static const Color latarTerang = Color(0xFFF4F6FA);
  static const Color permukaanTerang = Colors.white;
  static const Color garisTerang = Color(0xFFE5EAF2);
  static const Color bayanganTerang = Color(0xFF0F172A);
  static const Color teksUtamaTerang = Color(0xFF0F172A);
  static const Color teksSekunderTerang = Color(0xFF64748B);

  // Dark mode (Hitam Murni, Putih, & Aksen Biru)
  static const Color latarGelap = Color(0xFF0A0A0A);
  static const Color permukaanGelap = Color(0xFF141414);
  static const Color garisGelap = Color(0xFF262626);
  static const Color bayanganGelap = Color(0xFF000000);
  static const Color teksUtamaGelap = Color(0xFFFFFFFF);
  static const Color teksSekunderGelap = Color(0xFFA3A3A3);

  // Status semantik
  static const Color merahBahaya = Color(0xFFEF4444);
  static const Color hijauSukses = Color(0xFF16A34A);
  static const Color oranyePeringatan = Color(0xFFF59E0B);

  /// Helper dekorasi Flat Design 2.0: permukaan bersih, hairline border halus,
  /// dan bayangan elevasi lembut (subtle depth).
  static BoxDecoration dekorasiBrutal({
    required bool temaGelap,
    Color? warnaLatar,
    Color? warnaGaris,
    double radius = 14,
    double tebalGaris = 1,
    double offsetBayangan = 4,
  }) {
    final garis = warnaGaris ?? (temaGelap ? garisGelap : garisTerang);
    return BoxDecoration(
      color: warnaLatar ?? (temaGelap ? permukaanGelap : permukaanTerang),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: warnaLatar != null && warnaLatar == biruUtama
            ? Colors.transparent
            : garis,
        width: 1,
      ),
      boxShadow: offsetBayangan > 0
          ? [
              BoxShadow(
                color: temaGelap
                    ? Colors.black.withValues(alpha: 0.30)
                    : bayanganTerang.withValues(alpha: 0.06),
                offset: Offset(0, offsetBayangan),
                blurRadius: offsetBayangan * 3.5,
                spreadRadius: -1,
              ),
              BoxShadow(
                color: temaGelap
                    ? Colors.black.withValues(alpha: 0.16)
                    : bayanganTerang.withValues(alpha: 0.03),
                offset: const Offset(0, 1),
                blurRadius: 3,
              ),
            ]
          : null,
    );
  }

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
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: <TargetPlatform, PageTransitionsBuilder>{
          TargetPlatform.android: _TransisiGeserMulus(),
          TargetPlatform.iOS: _TransisiGeserMulus(),
          TargetPlatform.windows: _TransisiGeserMulus(),
          TargetPlatform.macOS: _TransisiGeserMulus(),
          TargetPlatform.linux: _TransisiGeserMulus(),
        },
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: Color(0xFF1E293B),
        contentTextStyle: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w600,
        ),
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
        titleTextStyle: TextStyle(
          color: teksUtamaTerang,
          fontSize: 18,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.2,
        ),
        shape: Border(
          bottom: BorderSide(color: garisTerang, width: 1),
        ),
      ),
      cardTheme: CardThemeData(
        color: permukaanTerang,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: garisTerang, width: 1),
        ),
        margin: EdgeInsets.zero,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: permukaanTerang,
        elevation: 6,
        shadowColor: bayanganTerang.withValues(alpha: 0.14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
        titleTextStyle: const TextStyle(
          color: teksUtamaTerang,
          fontSize: 18,
          fontWeight: FontWeight.w800,
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: permukaanTerang,
        elevation: 8,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: garisTerang,
        thickness: 1,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: permukaanTerang,
        selectedColor: biruUtama,
        labelStyle: const TextStyle(
          color: teksUtamaTerang,
          fontWeight: FontWeight.w600,
          fontSize: 12.5,
        ),
        secondaryLabelStyle: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
          fontSize: 12.5,
        ),
        side: const BorderSide(color: garisTerang, width: 1),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        checkmarkColor: Colors.white,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: biruUtama,
        foregroundColor: Colors.white,
        elevation: 3,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: biruUtama,
          foregroundColor: Colors.white,
          disabledBackgroundColor: const Color(0xFFCBD5E1),
          disabledForegroundColor: const Color(0xFF64748B),
          overlayColor: Colors.white,
          animationDuration: const Duration(milliseconds: 150),
          minimumSize: const Size(double.infinity, 52),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: biruUtama,
          foregroundColor: Colors.white,
          disabledBackgroundColor: const Color(0xFFCBD5E1),
          disabledForegroundColor: const Color(0xFF64748B),
          overlayColor: Colors.white,
          animationDuration: const Duration(milliseconds: 150),
          minimumSize: const Size(64, 44),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: permukaanTerang,
          foregroundColor: teksUtamaTerang,
          minimumSize: const Size(double.infinity, 52),
          side: const BorderSide(color: Color(0xFFD5DCE8), width: 1.2),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFFF8FAFC),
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
      primary: const Color(0xFF3B82F6),
      onPrimary: Colors.white,
      secondary: const Color(0xFF60A5FA),
      onSecondary: const Color(0xFF0B1220),
      surface: permukaanGelap,
      onSurface: teksUtamaGelap,
      error: const Color(0xFFF87171),
      onError: Colors.white,
      outline: garisGelap,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: skemaWarna,
      scaffoldBackgroundColor: latarGelap,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: <TargetPlatform, PageTransitionsBuilder>{
          TargetPlatform.android: _TransisiGeserMulus(),
          TargetPlatform.iOS: _TransisiGeserMulus(),
          TargetPlatform.windows: _TransisiGeserMulus(),
          TargetPlatform.macOS: _TransisiGeserMulus(),
          TargetPlatform.linux: _TransisiGeserMulus(),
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
        titleTextStyle: TextStyle(
          color: teksUtamaGelap,
          fontSize: 18,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.2,
        ),
        shape: Border(
          bottom: BorderSide(color: garisGelap, width: 1),
        ),
      ),
      cardTheme: CardThemeData(
        color: permukaanGelap,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: garisGelap, width: 1),
        ),
        margin: EdgeInsets.zero,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: permukaanGelap,
        elevation: 8,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
        titleTextStyle: const TextStyle(
          color: teksUtamaGelap,
          fontSize: 18,
          fontWeight: FontWeight.w800,
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: permukaanGelap,
        elevation: 8,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: garisGelap,
        thickness: 1,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: permukaanGelap,
        selectedColor: const Color(0xFF2563EB),
        labelStyle: const TextStyle(
          color: teksUtamaGelap,
          fontWeight: FontWeight.w600,
          fontSize: 12.5,
        ),
        secondaryLabelStyle: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
          fontSize: 12.5,
        ),
        side: const BorderSide(color: garisGelap, width: 1),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        checkmarkColor: Colors.white,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
        elevation: 3,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF2563EB),
          foregroundColor: Colors.white,
          disabledBackgroundColor: const Color(0xFF262626),
          disabledForegroundColor: const Color(0xFF737373),
          overlayColor: Colors.white,
          animationDuration: const Duration(milliseconds: 150),
          minimumSize: const Size(double.infinity, 52),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: const Color(0xFF2563EB),
          foregroundColor: Colors.white,
          disabledBackgroundColor: const Color(0xFF262626),
          disabledForegroundColor: const Color(0xFF737373),
          overlayColor: Colors.white,
          animationDuration: const Duration(milliseconds: 150),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          minimumSize: const Size(64, 44),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: permukaanGelap,
          foregroundColor: teksUtamaGelap,
          minimumSize: const Size(double.infinity, 52),
          side: const BorderSide(color: garisGelap, width: 1.2),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF1C1C1C),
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

/// Transisi halaman geser horizontal solid (tanpa cross-fade/berbayang)
/// dengan parallax halus untuk tombol masuk maupun tombol kembali (Back).
class _TransisiGeserMulus extends PageTransitionsBuilder {
  const _TransisiGeserMulus();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final kurvaMasuk = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    final kurvaKeluar = CurvedAnimation(
      parent: secondaryAnimation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );

    return SlideTransition(
      position: Tween<Offset>(
        begin: Offset.zero,
        end: const Offset(-0.18, 0),
      ).animate(kurvaKeluar),
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(1, 0),
          end: Offset.zero,
        ).animate(kurvaMasuk),
        child: child,
      ),
    );
  }
}
