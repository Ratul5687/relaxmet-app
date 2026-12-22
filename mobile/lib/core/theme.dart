import 'package:flutter/material.dart';

abstract final class AppColors {
  static const midnight = Color(0xFF050F20);
  static const navy = Color(0xFF08182E);
  static const navySoft = Color(0xFF102743);
  static const card = Color(0xFF10233D);
  static const cardBright = Color(0xFF173453);
  static const cyan = Color(0xFF66E5ED);
  static const cyanDark = Color(0xFF1C9FB8);
  // Text-safe teal for light surfaces: #1C9FB8 only reaches 2.96:1 on the
  // onboarding gradient, this variant reaches 5.83:1 and keeps the same hue.
  static const cyanOnLight = Color(0xFF0E6B7A);
  static const lavender = Color(0xFFA995F5);
  static const lightCard = Color(0xFFF4F5FF);
  static const lightInk = Color(0xFF14203A);

  // Existing names remain as semantic aliases for feature modules.
  static const pine = cyan;
  static const pineDark = midnight;
  static const jade = cyan;
  static const indigo = lavender;
  static const mint = Color(0xFF173852);
  static const ivory = midnight;
  static const ink = Color(0xFFF5F7FF);
  static const muted = Color(0xFFA6B7D2);
  static const line = Color(0xFF29415F);
  static const amber = Color(0xFFFFCB78);
  static const coral = Color(0xFFFF91A5);
  static const white = Colors.white;
}

abstract final class AppTheme {
  static ThemeData get light {
    const scheme = ColorScheme.dark(
      primary: AppColors.cyan,
      onPrimary: AppColors.midnight,
      secondary: AppColors.lavender,
      onSecondary: AppColors.midnight,
      tertiary: Color(0xFF8AF0D0),
      surface: AppColors.card,
      onSurface: AppColors.ink,
      error: AppColors.coral,
      onError: AppColors.midnight,
      outline: AppColors.line,
      surfaceContainerHighest: AppColors.cardBright,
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
            fontFamilyFallback: const [
              'Noto Sans Bengali',
              'Nirmala UI',
              'Vrinda',
              'Arial Unicode MS',
            ],
          )
          .copyWith(
            headlineLarge: base.textTheme.headlineLarge?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: -0.7,
              height: 1.18,
            ),
            headlineMedium: base.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: -0.35,
              height: 1.25,
            ),
            headlineSmall: base.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
              height: 1.25,
            ),
            titleLarge: base.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
              height: 1.35,
            ),
            titleMedium: base.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              height: 1.35,
            ),
            bodyLarge: base.textTheme.bodyLarge?.copyWith(height: 1.5),
            bodyMedium: base.textTheme.bodyMedium?.copyWith(
              height: 1.45,
              color: AppColors.muted,
            ),
            bodySmall: base.textTheme.bodySmall?.copyWith(
              height: 1.4,
              color: AppColors.muted,
            ),
          ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: AppColors.ink,
        elevation: 0,
        centerTitle: false,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(
          color: AppColors.ink,
          fontSize: 20,
          fontWeight: FontWeight.w800,
          height: 1.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.card.withValues(alpha: 0.94),
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(26),
          side: BorderSide(color: AppColors.line.withValues(alpha: 0.75)),
        ),
      ),
      listTileTheme: const ListTileThemeData(
        textColor: AppColors.ink,
        iconColor: AppColors.cyan,
        titleTextStyle: TextStyle(
          color: AppColors.ink,
          fontWeight: FontWeight.w700,
          fontSize: 14,
          height: 1.35,
        ),
        subtitleTextStyle: TextStyle(
          color: AppColors.muted,
          fontSize: 11.5,
          height: 1.4,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.navySoft.withValues(alpha: 0.86),
        hintStyle: const TextStyle(color: AppColors.muted, fontSize: 14),
        labelStyle: const TextStyle(color: AppColors.muted),
        prefixIconColor: AppColors.muted,
        suffixIconColor: AppColors.muted,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(17),
          borderSide: const BorderSide(color: AppColors.line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(17),
          borderSide: const BorderSide(color: AppColors.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(17),
          borderSide: const BorderSide(color: AppColors.cyan, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(17),
          borderSide: const BorderSide(color: AppColors.coral),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.cyan,
          foregroundColor: AppColors.midnight,
          minimumSize: const Size(64, 54),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(17),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
          disabledBackgroundColor: AppColors.line,
          disabledForegroundColor: AppColors.muted,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.cyan,
          minimumSize: const Size(64, 52),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
          side: const BorderSide(color: AppColors.line),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(17),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.cyan,
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 76,
        elevation: 0,
        backgroundColor: Colors.transparent,
        indicatorColor: AppColors.cyan.withValues(alpha: 0.14),
        indicatorShape: const StadiumBorder(),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        surfaceTintColor: Colors.transparent,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontSize: 10.5,
            letterSpacing: 0.1,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w800
                : FontWeight.w500,
            color: states.contains(WidgetState.selected)
                ? AppColors.cyan
                : AppColors.muted,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: states.contains(WidgetState.selected) ? 24 : 22,
            color: states.contains(WidgetState.selected)
                ? AppColors.cyan
                : AppColors.muted,
          ),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: AppColors.navySoft,
        selectedColor: AppColors.cyan.withValues(alpha: 0.2),
        labelStyle: const TextStyle(
          color: AppColors.ink,
          fontWeight: FontWeight.w600,
        ),
        side: const BorderSide(color: AppColors.line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          backgroundColor: AppColors.navySoft,
          foregroundColor: AppColors.muted,
          selectedBackgroundColor: AppColors.cyan.withValues(alpha: 0.18),
          selectedForegroundColor: AppColors.cyan,
          side: const BorderSide(color: AppColors.line),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.line,
        thickness: 1,
        space: 1,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.cyan,
        linearTrackColor: AppColors.line,
        circularTrackColor: AppColors.line,
      ),
      sliderTheme: SliderThemeData(
        trackHeight: 4,
        activeTrackColor: AppColors.cyan,
        inactiveTrackColor: AppColors.line,
        thumbColor: AppColors.cyan,
        overlayColor: AppColors.cyan.withValues(alpha: 0.14),
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.cardBright,
        contentTextStyle: const TextStyle(color: AppColors.ink, height: 1.4),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.card,
        surfaceTintColor: Colors.transparent,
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
