// ignore: deprecated_member_use
import 'package:flutter/material.dart';

abstract final class AdminColors {
  static const cyan = Color(0xFF66E5ED);
  static const navy = Color(0xFF08182E);
  static const midnight = Color(0xFF050F20);
  static const card = Color(0xFF10233D);
  static const elevated = Color(0xFF173852);
  static const purple = Color(0xFFA995F5);
  static const ink = Color(0xFFF5F7FF);
  static const muted = Color(0xFFA6B7D2);
  static const line = Color(0xFF29415F);
  static const amber = Color(0xFFFFCB78);
  static const coral = Color(0xFFFF91A5);
  static const green = Color(0xFF79E2B3);
}

ThemeData buildAdminTheme() {
  return ThemeData(
    useMaterial3: true,
    colorScheme: const ColorScheme.dark(
      primary: AdminColors.cyan,
      secondary: AdminColors.purple,
      surface: AdminColors.card,
      onSurface: AdminColors.ink,
      error: AdminColors.coral,
      outline: AdminColors.line,
    ),
    scaffoldBackgroundColor: AdminColors.midnight,
    appBarTheme: const AppBarTheme(
      backgroundColor: AdminColors.navy,
      foregroundColor: AdminColors.ink,
      elevation: 0,
      centerTitle: false,
      surfaceTintColor: Colors.transparent,
    ),
    cardTheme: CardThemeData(
      color: AdminColors.card.withValues(alpha: 0.96),
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AdminColors.line),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AdminColors.midnight.withValues(alpha: 0.45),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AdminColors.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AdminColors.cyan, width: 1.5),
      ),
    ),
    navigationRailTheme: const NavigationRailThemeData(
      backgroundColor: AdminColors.navy,
      selectedIconTheme: IconThemeData(color: AdminColors.cyan),
      selectedLabelTextStyle: TextStyle(color: AdminColors.cyan),
      unselectedLabelTextStyle: TextStyle(color: AdminColors.muted),
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AdminColors.elevated,
      contentTextStyle: TextStyle(color: AdminColors.ink),
    ),
    dividerTheme: const DividerThemeData(color: AdminColors.line),
    textTheme: ThemeData.dark().textTheme.apply(
      fontFamilyFallback: const [
        'Noto Sans Bengali',
        'Nirmala UI',
        'Vrinda',
        'Arial Unicode MS',
      ],
      bodyColor: AdminColors.ink,
      displayColor: AdminColors.ink,
    ),
  );
}
