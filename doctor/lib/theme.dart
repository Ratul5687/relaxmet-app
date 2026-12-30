import 'package:flutter/material.dart';

/// Palette approved for the RelaxMet Doctor product line. It stays inside the
/// RelaxMet family (deep teal, mint, cream, navy) and never borrows the
/// patient app's accent colours.
abstract final class DoctorPalette {
  static const deepTeal = Color(0xFF0B4F45);
  static const teal = Color(0xFF0F6B5C);
  static const mint = Color(0xFF4FE3B0);
  static const cream = Color(0xFFF7F8F5);
  static const navy = Color(0xFF0A2740);
  static const gold = Color(0xFFE8B23A);
  static const ink = Color(0xFF14231F);
  static const muted = Color(0xFF5C6B66);
  static const line = Color(0xFFDCE3DE);
  static const danger = Color(0xFFB3261E);
  static const warning = Color(0xFF8A6A15);
}

ThemeData buildDoctorTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: DoctorPalette.teal,
    brightness: Brightness.light,
    primary: DoctorPalette.deepTeal,
    secondary: DoctorPalette.mint,
    surface: Colors.white,
    error: DoctorPalette.danger,
  );

  const radius = BorderRadius.all(Radius.circular(14));

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: DoctorPalette.cream,
    appBarTheme: const AppBarTheme(
      backgroundColor: DoctorPalette.cream,
      foregroundColor: DoctorPalette.ink,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: DoctorPalette.ink,
        fontSize: 19,
        fontWeight: FontWeight.w700,
      ),
    ),
    textTheme: const TextTheme(
      bodyMedium: TextStyle(color: DoctorPalette.ink, height: 1.45),
      bodySmall: TextStyle(color: DoctorPalette.muted, height: 1.4),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: const OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: DoctorPalette.line),
      ),
      enabledBorder: const OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: DoctorPalette.line),
      ),
      focusedBorder: const OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: DoctorPalette.teal, width: 1.6),
      ),
      errorBorder: const OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: DoctorPalette.danger),
      ),
      focusedErrorBorder: const OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: DoctorPalette.danger, width: 1.6),
      ),
      labelStyle: const TextStyle(color: DoctorPalette.muted),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: DoctorPalette.deepTeal,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(52),
        shape: const RoundedRectangleBorder(borderRadius: radius),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: DoctorPalette.deepTeal),
    ),
    dividerTheme: const DividerThemeData(
      color: DoctorPalette.line,
      space: 1,
      thickness: 1,
    ),
    cardTheme: const CardThemeData(
      color: Colors.white,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(18)),
        side: BorderSide(color: DoctorPalette.line),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: Colors.white,
      selectedColor: DoctorPalette.teal.withValues(alpha: 0.12),
      side: const BorderSide(color: DoctorPalette.line),
      labelStyle: const TextStyle(color: DoctorPalette.ink, fontSize: 13),
      shape: const StadiumBorder(),
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: DoctorPalette.navy,
      contentTextStyle: TextStyle(color: Colors.white),
    ),
  );
}
