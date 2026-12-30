import 'package:flutter/material.dart';

import '../theme.dart';

/// RelaxMet Doctor brand assets.
///
/// The artwork lives in `brand/relaxmet-doctor` and is copied to
/// `doctor/assets/brand` at the same fidelity. The horizontal and stacked
/// lockups are transparent PNGs with navy wordmarks, so they are used on the
/// cream/white surfaces of the app; [DoctorLogoLockupOnDark] is the variant with
/// the baked navy field for dark surfaces.
abstract final class DoctorBrand {
  static const stacked = 'assets/brand/logo-stacked.png';
  static const horizontal = 'assets/brand/logo-horizontal.png';
  static const horizontalDark = 'assets/brand/logo-horizontal-dark.png';
  static const mark = 'assets/brand/mark-512.png';
  static const appIcon = 'assets/brand/app-icon-192.png';

  /// Native aspect ratio of the stacked lockup (1520 x 1488).
  static const stackedRatio = 1520 / 1488;

  /// Native aspect ratio of the horizontal lockup (2160 x 859).
  static const horizontalRatio = 2160 / 859;
}

/// Symbol only — used where the wordmark is already present in text.
class DoctorLogoMark extends StatelessWidget {
  const DoctorLogoMark({super.key, this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      DoctorBrand.mark,
      width: size,
      height: size,
      filterQuality: FilterQuality.high,
      semanticLabel: 'RelaxMet Doctor',
    );
  }
}

/// Full horizontal lockup for app bars and inline headers on light surfaces.
class DoctorLogoLockup extends StatelessWidget {
  const DoctorLogoLockup({super.key, this.height = 26});

  final double height;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      DoctorBrand.horizontal,
      height: height,
      width: height * DoctorBrand.horizontalRatio,
      filterQuality: FilterQuality.high,
      semanticLabel: 'RelaxMet Doctor',
    );
  }
}

/// Stacked lockup for splash, sign-in and registration screens.
class DoctorLogoStacked extends StatelessWidget {
  const DoctorLogoStacked({super.key, this.width = 230});

  final double width;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      DoctorBrand.stacked,
      width: width,
      height: width / DoctorBrand.stackedRatio,
      filterQuality: FilterQuality.high,
      semanticLabel: 'RelaxMet Doctor',
    );
  }
}

/// Lockup for dark surfaces (the asset carries its own navy field).
class DoctorLogoLockupOnDark extends StatelessWidget {
  const DoctorLogoLockupOnDark({super.key, this.width = 200});

  final double width;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Image.asset(
        DoctorBrand.horizontalDark,
        width: width,
        height: width / DoctorBrand.horizontalRatio,
        filterQuality: FilterQuality.high,
        semanticLabel: 'RelaxMet Doctor',
      ),
    );
  }
}

/// Two-tone wordmark for places that need text instead of an image (for
/// example the compact app bar of the signed-in shell).
class DoctorWordmark extends StatelessWidget {
  const DoctorWordmark({super.key, this.fontSize = 24, this.align});

  final double fontSize;
  final TextAlign? align;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: 'RelaxMet',
            style: TextStyle(
              color: DoctorPalette.navy,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
            ),
          ),
          TextSpan(
            text: ' Doctor',
            style: TextStyle(
              color: DoctorPalette.deepTeal,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.2,
            ),
          ),
        ],
      ),
      textAlign: align ?? TextAlign.start,
      style: TextStyle(fontSize: fontSize, height: 1.15),
    );
  }
}
