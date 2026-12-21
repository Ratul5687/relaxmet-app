import 'package:flutter/material.dart';

/// The official RelaxMet emblem, kept at its original square aspect ratio.
class RelaxMetMark extends StatelessWidget {
  const RelaxMetMark({super.key, this.size = 48});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.04),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(size * 0.24),
      ),
      child: Image.asset(
        'assets/brand/relaxmet-mark.png',
        fit: BoxFit.contain,
        semanticLabel: 'RelaxMet',
      ),
    );
  }
}
