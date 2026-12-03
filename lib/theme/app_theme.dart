import 'package:flutter/material.dart';

class AppTheme {
  static bool _isDark = false;
  static bool get isDark => _isDark;
  static void setDark(bool dark) {
    _isDark = dark;
  }

  // Light Palette — Beatles 'White Album' Minimalist
  static const Color _lightBackground = Color(0xFFFAFAFA);
  static const Color _lightSurface = Color(0xFFFFFFFF);
  static const Color _lightSurfaceMuted = Color(0xFFF4F4F5);
  static const Color _lightBorder = Color(0xFFE4E4E7);
  static const Color _lightBorderDark = Color(0xFFD4D4D8);
  static const Color _lightPrimary = Color(0xFF18181B);
  static const Color _lightPrimaryLight = Color(0xFF27272A);
  static const Color _lightOnPrimary = Color(0xFFFFFFFF);
  static const Color _lightTextPrimary = Color(0xFF09090B);
  static const Color _lightTextSecondary = Color(0xFF52525B);
  static const Color _lightTextMuted = Color(0xFFA1A1AA);

  // Dark Palette — Minimalist Obsidian (follows System Night Mode)
  static const Color _darkBackground = Color(0xFF09090B);
  static const Color _darkSurface = Color(0xFF141417);
  static const Color _darkSurfaceMuted = Color(0xFF1E1E22);
  static const Color _darkBorder = Color(0xFF27272A);
  static const Color _darkBorderDark = Color(0xFF3F3F46);
  static const Color _darkPrimary = Color(0xFFFAFAFA);
  static const Color _darkPrimaryLight = Color(0xFFE4E4E7);
  static const Color _darkOnPrimary = Color(0xFF09090B);
  static const Color _darkTextPrimary = Color(0xFFFAFAFA);
  static const Color _darkTextSecondary = Color(0xFFA1A1AA);
  static const Color _darkTextMuted = Color(0xFF71717A);

  // Dynamic Theme-Aware Getters
  static Color get background => _isDark ? _darkBackground : _lightBackground;
  static Color get surface => _isDark ? _darkSurface : _lightSurface;
  static Color get surfaceMuted =>
      _isDark ? _darkSurfaceMuted : _lightSurfaceMuted;
  static Color get border => _isDark ? _darkBorder : _lightBorder;
  static Color get borderDark => _isDark ? _darkBorderDark : _lightBorderDark;
  static Color get primary => _isDark ? _darkPrimary : _lightPrimary;
  static Color get primaryLight =>
      _isDark ? _darkPrimaryLight : _lightPrimaryLight;
  static Color get onPrimary => _isDark ? _darkOnPrimary : _lightOnPrimary;
  static Color get textPrimary =>
      _isDark ? _darkTextPrimary : _lightTextPrimary;
  static Color get textSecondary =>
      _isDark ? _darkTextSecondary : _lightTextSecondary;
  static Color get textMuted => _isDark ? _darkTextMuted : _lightTextMuted;

  // Shared Semantic Accent Colors
  static const Color accent = Color(0xFF0D9488);
  static const Color success = Color(0xFF10B981);
  static const Color warning = Color(0xFFF59E0B);
  static const Color danger = Color(0xFFEF4444);

  static ThemeData get whiteAlbumTheme => _buildTheme(Brightness.light);
  static ThemeData get darkTheme => _buildTheme(Brightness.dark);

  static ThemeData _buildTheme(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final bg = dark ? _darkBackground : _lightBackground;
    final surf = dark ? _darkSurface : _lightSurface;
    final surfMuted = dark ? _darkSurfaceMuted : _lightSurfaceMuted;
    final brd = dark ? _darkBorder : _lightBorder;
    final prim = dark ? _darkPrimary : _lightPrimary;
    final primLight = dark ? _darkPrimaryLight : _lightPrimaryLight;
    final onPrim = dark ? _darkOnPrimary : _lightOnPrimary;
    final txtPrim = dark ? _darkTextPrimary : _lightTextPrimary;
    final txtSec = dark ? _darkTextSecondary : _lightTextSecondary;
    final txtMuted = dark ? _darkTextMuted : _lightTextMuted;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      scaffoldBackgroundColor: bg,
      primaryColor: prim,
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: prim,
        onPrimary: onPrim,
        secondary: primLight,
        onSecondary: onPrim,
        error: danger,
        onError: Colors.white,
        surface: surf,
        onSurface: txtPrim,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: surf,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: true,
        titleTextStyle: TextStyle(
          color: txtPrim,
          fontSize: 15,
          fontWeight: FontWeight.w700,
          letterSpacing: 2.0,
        ),
        iconTheme: IconThemeData(color: txtPrim),
      ),
      cardTheme: CardThemeData(
        color: surf,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: brd, width: 1),
        ),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: surf,
        selectedItemColor: prim,
        unselectedItemColor: txtMuted,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
        selectedLabelStyle: const TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 11,
          letterSpacing: 0.5,
        ),
        unselectedLabelStyle: const TextStyle(
          fontWeight: FontWeight.w500,
          fontSize: 11,
          letterSpacing: 0.5,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: prim,
          foregroundColor: onPrim,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfMuted,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: brd),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: brd),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: prim, width: 1.5),
        ),
        labelStyle: TextStyle(color: txtSec, fontSize: 13),
        hintStyle: TextStyle(color: txtMuted, fontSize: 13),
      ),
    );
  }
}
