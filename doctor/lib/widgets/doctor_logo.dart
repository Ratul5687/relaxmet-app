import 'package:flutter/material.dart';

import '../theme.dart';

/// Temporary, deliberately neutral placeholder for the RelaxMet Doctor logo.
///
/// The owner supplies the final logo separately. Until then this widget and the
/// launcher icons stay greyscale and generic so no invented identity ships.
class DoctorLogoPlaceholder extends StatelessWidget {
  const DoctorLogoPlaceholder({
    super.key,
    this.size = 96,
    this.showCaption = false,
  });

  final double size;
  final bool showCaption;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: const Color(0xFFE7E9E8),
            borderRadius: BorderRadius.circular(size * 0.26),
            border: Border.all(color: const Color(0xFFC3CAC6)),
          ),
          child: Icon(
            Icons.image_outlined,
            size: size * 0.42,
            color: const Color(0xFF8D9793),
          ),
        ),
        if (showCaption) ...[
          const SizedBox(height: 8),
          Text(
            'অস্থায়ী লোগো — চূড়ান্ত লোগো পরে যুক্ত হবে',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 10.5, color: DoctorPalette.muted),
          ),
        ],
      ],
    );
  }
}

/// Two-tone wordmark for the Doctor app name.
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
              color: DoctorPalette.teal,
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
