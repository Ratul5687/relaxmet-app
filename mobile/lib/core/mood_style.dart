import 'package:flutter/material.dart';

import 'theme.dart';

const _labelsBengali = {
  1: 'খুব খারাপ',
  2: 'খারাপ',
  3: 'মাঝারি',
  4: 'ভালো',
  5: 'দারুণ',
};

const _labelsEnglish = {
  1: 'Very low',
  2: 'Low',
  3: 'Okay',
  4: 'Good',
  5: 'Great',
};

String moodLabel(int level, bool bengali) {
  final labels = bengali ? _labelsBengali : _labelsEnglish;
  return labels[level] ?? '';
}

IconData moodIcon(int level) {
  return switch (level) {
    1 => Icons.sentiment_very_dissatisfied_rounded,
    2 => Icons.sentiment_dissatisfied_rounded,
    3 => Icons.sentiment_neutral_rounded,
    4 => Icons.sentiment_satisfied_rounded,
    _ => Icons.sentiment_very_satisfied_rounded,
  };
}

Color moodColor(int level) {
  return switch (level) {
    1 => AppColors.coral,
    2 => const Color(0xFFD98A5F),
    3 => AppColors.amber,
    4 => AppColors.jade,
    _ => AppColors.pine,
  };
}
