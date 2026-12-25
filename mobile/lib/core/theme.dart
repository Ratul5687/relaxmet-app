import 'package:flutter/material.dart';

/// RelaxMet design tokens.
///
/// The palette follows the reference wellness design: a warm ivory canvas,
/// ink-brown typography, hairline warm borders and pastel accent surfaces.
/// Historical token names (`navy`, `card`, `cyan`, …) are kept as semantic
/// aliases so every feature module keeps compiling while rendering the new
/// light identity.
abstract final class AppColors {
  // Canvas and surfaces.
  static const canvas = Color(0xFFFAF5EC);
  static const canvasDeep = Color(0xFFF5ECDE);
  static const surface = Color(0xFFFFFDF9);
  static const surfaceAlt = Color(0xFFF7F0E3);
  static const softFill = Color(0xFFF4ECDD);

  // Typography.
  static const ink = Color(0xFF2E2A24);
  static const muted = Color(0xFF857B6E);
  static const faint = Color(0xFFB4A997);
  static const line = Color(0xFFEDE2D1);

  // Primary accent (calm teal, as used by the reference play button).
  static const teal = Color(0xFF2F8B7A);
  static const tealDark = Color(0xFF1F6B5D);
  static const tealSoft = Color(0xFFDCEFE8);

  // Pastel accents.
  static const amberSoft = Color(0xFFFDECC8);
  static const mintSoft = Color(0xFFDCEFE8);
  static const lavenderSoft = Color(0xFFE7E1F9);
  static const peachSoft = Color(0xFFFBE2D2);
  static const roseSoft = Color(0xFFFBDDE0);

  // Legacy aliases used by feature modules.
  static const midnight = ink;
  static const navy = surface;
  static const navySoft = surfaceAlt;
  static const card = surface;
  static const cardBright = surface;
  static const cyan = teal;
  static const cyanDark = tealDark;
  static const cyanOnLight = tealDark;
  static const lavender = Color(0xFF6B5AAE);
  static const lightCard = surface;
  static const lightInk = ink;
  static const pine = teal;
  static const pineDark = tealDark;
  static const jade = Color(0xFF3E9C7C);
  static const indigo = lavender;
  static const mint = mintSoft;
  static const ivory = canvas;
  static const amber = Color(0xFFC98A22);
  static const coral = Color(0xFFC4605A);
  static const white = Colors.white;
}

abstract final class AppShadows {
  static const soft = <BoxShadow>[
    BoxShadow(
      color: Color(0x122E2A24),
      blurRadius: 18,
      offset: Offset(0, 8),
    ),
  ];

  static const lifted = <BoxShadow>[
    BoxShadow(
      color: Color(0x1A2E2A24),
      blurRadius: 28,
      offset: Offset(0, 14),
    ),
  ];

  static const nav = <BoxShadow>[
    BoxShadow(
      color: Color(0x242E2A24),
      blurRadius: 26,
      offset: Offset(0, 10),
    ),
  ];
}

abstract final class AppRadius {
  static const card = 22.0;
  static const chip = 18.0;
  static const button = 17.0;
  static const sheet = 28.0;
}

abstract final class AppTheme {
  static const _bengaliFallback = <String>[
    'Noto Sans Bengali',
    'NotoSerifBengali',
    'Nirmala UI',
    'Vrinda',
    'Arial Unicode MS',
  ];

  static ThemeData get light {
    const scheme = ColorScheme.light(
      primary: AppColors.teal,
      onPrimary: Colors.white,
      primaryContainer: AppColors.tealSoft,
      onPrimaryContainer: AppColors.tealDark,
      secondary: AppColors.lavender,
      onSecondary: Colors.white,
      secondaryContainer: AppColors.lavenderSoft,
      onSecondaryContainer: Color(0xFF463775),
      tertiary: AppColors.amber,
      onTertiary: Colors.white,
      surface: AppColors.surface,
      onSurface: AppColors.ink,
      surfaceContainerHighest: AppColors.surfaceAlt,
      onSurfaceVariant: AppColors.muted,
      error: AppColors.coral,
      onError: Colors.white,
      outline: AppColors.line,
      outlineVariant: AppColors.line,
      shadow: Color(0x1A2E2A24),
    );
    final base = ThemeData(useMaterial3: true, colorScheme: scheme);
    return base.copyWith(
      scaffoldBackgroundColor: Colors.transparent,
      splashFactory: InkSparkle.splashFactory,
      iconTheme: const IconThemeData(color: AppColors.ink),
      textTheme: base.textTheme
          .apply(
            bodyColor: AppColors.ink,
            displayColor: AppColors.ink,
            fontFamilyFallback: _bengaliFallback,
          )
          .copyWith(
            headlineLarge: base.textTheme.headlineLarge?.copyWith(
              fontWeight: FontWeight.w800,
              fontSize: 30,
              letterSpacing: -0.5,
              height: 1.28,
              color: AppColors.ink,
            ),
            headlineMedium: base.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w800,
              fontSize: 25,
              letterSpacing: -0.3,
              height: 1.3,
              color: AppColors.ink,
            ),
            headlineSmall: base.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
              fontSize: 21,
              height: 1.34,
              color: AppColors.ink,
            ),
            titleLarge: base.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
              fontSize: 18,
              height: 1.38,
              color: AppColors.ink,
            ),
            titleMedium: base.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              fontSize: 15,
              height: 1.42,
              color: AppColors.ink,
            ),
            titleSmall: base.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              fontSize: 13,
              height: 1.42,
              color: AppColors.ink,
            ),
            bodyLarge: base.textTheme.bodyLarge?.copyWith(
              fontSize: 14.5,
              height: 1.6,
              color: AppColors.ink,
            ),
            bodyMedium: base.textTheme.bodyMedium?.copyWith(
              fontSize: 13,
              height: 1.58,
              color: AppColors.muted,
            ),
            bodySmall: base.textTheme.bodySmall?.copyWith(
              fontSize: 11.5,
              height: 1.55,
              color: AppColors.muted,
            ),
            labelLarge: base.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w700,
              fontSize: 13.5,
              color: AppColors.ink,
            ),
          ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: AppColors.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        surfaceTintColor: Colors.transparent,
        iconTheme: IconThemeData(color: AppColors.ink, size: 22),
        titleTextStyle: TextStyle(
          color: AppColors.ink,
          fontSize: 17,
          fontWeight: FontWeight.w800,
          height: 1.35,
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: const BorderSide(color: AppColors.line),
        ),
      ),
      listTileTheme: const ListTileThemeData(
        textColor: AppColors.ink,
        iconColor: AppColors.teal,
        titleTextStyle: TextStyle(
          color: AppColors.ink,
          fontWeight: FontWeight.w700,
          fontSize: 14,
          height: 1.4,
        ),
        subtitleTextStyle: TextStyle(
          color: AppColors.muted,
          fontSize: 11.5,
          height: 1.5,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        hintStyle: const TextStyle(
          color: AppColors.faint,
          fontSize: 13.5,
          height: 1.45,
        ),
        labelStyle: const TextStyle(color: AppColors.muted),
        prefixIconColor: AppColors.muted,
        suffixIconColor: AppColors.muted,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.button),
          borderSide: const BorderSide(color: AppColors.line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.button),
          borderSide: const BorderSide(color: AppColors.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.button),
          borderSide: const BorderSide(color: AppColors.teal, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.button),
          borderSide: const BorderSide(color: AppColors.coral),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.button),
          borderSide: const BorderSide(color: AppColors.coral, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.teal,
          foregroundColor: Colors.white,
          minimumSize: const Size(64, 52),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.button),
          ),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 14.5,
            height: 1.3,
          ),
          disabledBackgroundColor: AppColors.softFill,
          disabledForegroundColor: AppColors.faint,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.tealDark,
          minimumSize: const Size(64, 50),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
          side: const BorderSide(color: AppColors.line),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.button),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.tealDark,
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 62,
        elevation: 0,
        backgroundColor: Colors.transparent,
        indicatorColor: Colors.transparent,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        surfaceTintColor: Colors.transparent,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontSize: 9.5,
            height: 1.3,
            letterSpacing: 0.1,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w800
                : FontWeight.w500,
            color: states.contains(WidgetState.selected)
                ? AppColors.tealDark
                : AppColors.muted,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 22,
            color: states.contains(WidgetState.selected)
                ? AppColors.tealDark
                : AppColors.muted,
          ),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: AppColors.surface,
        selectedColor: AppColors.tealSoft,
        labelStyle: const TextStyle(
          color: AppColors.ink,
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
        secondaryLabelStyle: const TextStyle(
          color: AppColors.tealDark,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
        side: const BorderSide(color: AppColors.line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.muted,
          selectedBackgroundColor: AppColors.tealSoft,
          selectedForegroundColor: AppColors.tealDark,
          side: const BorderSide(color: AppColors.line),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.line,
        thickness: 1,
        space: 1,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.teal,
        linearTrackColor: AppColors.line,
        circularTrackColor: AppColors.line,
      ),
      sliderTheme: SliderThemeData(
        trackHeight: 4,
        activeTrackColor: AppColors.teal,
        inactiveTrackColor: AppColors.line,
        thumbColor: AppColors.teal,
        overlayColor: AppColors.teal.withValues(alpha: 0.12),
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: const WidgetStatePropertyAll(Colors.white),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppColors.teal
              : AppColors.line,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.ink,
        contentTextStyle: const TextStyle(
          color: Colors.white,
          height: 1.45,
          fontSize: 12.5,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.sheet),
        ),
        titleTextStyle: const TextStyle(
          color: AppColors.ink,
          fontSize: 17,
          fontWeight: FontWeight.w800,
          height: 1.35,
        ),
        contentTextStyle: const TextStyle(
          color: AppColors.muted,
          fontSize: 13,
          height: 1.6,
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        dragHandleColor: AppColors.line,
        showDragHandle: true,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: AppColors.line),
        ),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.macOS: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
        },
      ),
    );
  }
}
