import 'package:flutter/material.dart';

/// Design tokens for RelaxMet Doctor.
///
/// The palette is the navy / teal / mint family used across the RelaxMet
/// product line: a deep navy chrome for headers and navigation, a teal-mint
/// gradient for primary actions, and a very light cream page background that
/// lets white cards carry the content.
abstract final class DoctorPalette {
  static const navy = Color(0xFF0B2545);
  static const navyDeep = Color(0xFF071A31);
  static const navySoft = Color(0xFF163A5F);

  static const teal = Color(0xFF0E7C66);
  static const tealDark = Color(0xFF0A5F4F);
  static const mint = Color(0xFF7CC1B0);
  static const mintBright = Color(0xFF52D6AE);
  static const mintSoft = Color(0xFFEAF6F2);

  static const cream = Color(0xFFF6F8F7);
  static const white = Colors.white;

  static const ink = Color(0xFF12241E);
  static const muted = Color(0xFF61736C);
  static const line = Color(0xFFE3E9E6);

  static const green = Color(0xFF2F855A);
  static const greenSoft = Color(0xFFE7F4ED);
  static const gold = Color(0xFFB7791F);
  static const amberSoft = Color(0xFFFCF2E1);
  static const blue = Color(0xFF2B6CB0);
  static const blueSoft = Color(0xFFE8F0FA);
  static const danger = Color(0xFFC0392B);
  static const dangerSoft = Color(0xFFFBEAE8);

  // Legacy aliases kept so older helpers keep one single source of colour.
  static const deepTeal = tealDark;
  static const warning = gold;

  static const brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF0B2545), Color(0xFF12406B)],
  );

  static const mintGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF0E7C66), Color(0xFF3FAE93)],
  );

  static const cardShadow = <BoxShadow>[
    BoxShadow(
      color: Color(0x0F0B2545),
      blurRadius: 22,
      offset: Offset(0, 8),
    ),
  ];
}

abstract final class DoctorText {
  static const display = TextStyle(
    fontSize: 24,
    fontWeight: FontWeight.w800,
    color: DoctorPalette.ink,
    height: 1.2,
    letterSpacing: -0.4,
  );

  static const title = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w700,
    color: DoctorPalette.ink,
    height: 1.25,
  );

  static const subtitle = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w600,
    color: DoctorPalette.ink,
    height: 1.35,
  );

  static const body = TextStyle(
    fontSize: 13.5,
    color: DoctorPalette.ink,
    height: 1.5,
  );

  static const caption = TextStyle(
    fontSize: 12,
    color: DoctorPalette.muted,
    height: 1.45,
  );

  static const label = TextStyle(
    fontSize: 12.5,
    fontWeight: FontWeight.w600,
    color: DoctorPalette.muted,
    letterSpacing: 0.2,
  );
}

ThemeData buildDoctorTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: DoctorPalette.teal,
    brightness: Brightness.light,
    primary: DoctorPalette.navy,
    secondary: DoctorPalette.teal,
    surface: Colors.white,
    error: DoctorPalette.danger,
  );

  const fieldRadius = BorderRadius.all(Radius.circular(14));

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: DoctorPalette.cream,
    visualDensity: VisualDensity.standard,
    splashFactory: InkSparkle.splashFactory,
    appBarTheme: const AppBarTheme(
      backgroundColor: DoctorPalette.cream,
      foregroundColor: DoctorPalette.ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: DoctorPalette.ink,
        fontSize: 18,
        fontWeight: FontWeight.w700,
      ),
    ),
    textTheme: const TextTheme(
      bodyLarge: DoctorText.body,
      bodyMedium: DoctorText.body,
      bodySmall: DoctorText.caption,
      titleLarge: DoctorText.title,
      titleMedium: DoctorText.subtitle,
      labelLarge: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      hintStyle: const TextStyle(color: DoctorPalette.muted, fontSize: 13.5),
      prefixIconColor: DoctorPalette.muted,
      suffixIconColor: DoctorPalette.muted,
      border: const OutlineInputBorder(
        borderRadius: fieldRadius,
        borderSide: BorderSide(color: DoctorPalette.line),
      ),
      enabledBorder: const OutlineInputBorder(
        borderRadius: fieldRadius,
        borderSide: BorderSide(color: DoctorPalette.line),
      ),
      focusedBorder: const OutlineInputBorder(
        borderRadius: fieldRadius,
        borderSide: BorderSide(color: DoctorPalette.teal, width: 1.6),
      ),
      errorBorder: const OutlineInputBorder(
        borderRadius: fieldRadius,
        borderSide: BorderSide(color: DoctorPalette.danger),
      ),
      focusedErrorBorder: const OutlineInputBorder(
        borderRadius: fieldRadius,
        borderSide: BorderSide(color: DoctorPalette.danger, width: 1.6),
      ),
      labelStyle: const TextStyle(color: DoctorPalette.muted),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: DoctorPalette.navy,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(52),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(14)),
        ),
        textStyle: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: DoctorPalette.teal,
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: DoctorPalette.navy,
        minimumSize: const Size.fromHeight(52),
        side: const BorderSide(color: DoctorPalette.line),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(14)),
        ),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: DoctorPalette.line,
      space: 1,
      thickness: 1,
    ),
    cardTheme: const CardThemeData(
      color: Colors.white,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(18)),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: Colors.white,
      selectedColor: DoctorPalette.mintSoft,
      side: const BorderSide(color: DoctorPalette.line),
      labelStyle: const TextStyle(color: DoctorPalette.ink, fontSize: 13),
      showCheckmark: false,
      shape: const StadiumBorder(),
    ),
    dialogTheme: const DialogThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(22)),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: DoctorPalette.navy,
      contentTextStyle: TextStyle(color: Colors.white, fontSize: 13.5),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: DoctorPalette.teal,
      linearTrackColor: DoctorPalette.line,
    ),
    tabBarTheme: const TabBarThemeData(
      labelColor: DoctorPalette.navy,
      unselectedLabelColor: DoctorPalette.muted,
      indicatorColor: DoctorPalette.teal,
      dividerColor: Colors.transparent,
      labelStyle: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
      unselectedLabelStyle: TextStyle(fontSize: 13.5),
    ),
  );
}
