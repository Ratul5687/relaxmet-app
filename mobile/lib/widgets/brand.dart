import 'package:flutter/material.dart';

import '../core/theme.dart';

class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 48, this.onDark = false});

  final double size;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.06),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.surface,
        border: Border.all(
          color: onDark
              ? Colors.white.withValues(alpha: 0.55)
              : AppColors.tealDark.withValues(alpha: 0.18),
          width: 1.4,
        ),
        boxShadow: onDark
            ? [
                BoxShadow(
                  color: AppColors.teal.withValues(alpha: 0.4),
                  blurRadius: size * 0.42,
                  spreadRadius: size * 0.03,
                ),
              ]
            : AppShadows.soft,
      ),
      child: Image.asset(
        'assets/brand/relaxmet-mark.png',
        fit: BoxFit.contain,
        semanticLabel: 'RelaxMet',
      ),
    );
  }
}

class BrandName extends StatelessWidget {
  const BrandName({super.key, this.onDark = false, this.compact = false});

  final bool onDark;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final color = onDark ? Colors.white : AppColors.lightInk;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        BrandMark(size: compact ? 40 : 48, onDark: onDark),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'RelaxMet',
              style: TextStyle(
                color: color,
                fontSize: compact ? 18 : 22,
                fontWeight: FontWeight.w800,
                height: 1.15,
              ),
            ),
            if (!compact)
              Text(
                'Relax • Heal • Grow • Live Better',
                style: TextStyle(
                  color: onDark ? AppColors.cyan : AppColors.cyanDark,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.4,
                ),
              ),
          ],
        ),
      ],
    );
  }
}
