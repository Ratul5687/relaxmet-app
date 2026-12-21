import 'package:flutter/material.dart';

import '../data/audio_catalog.dart';

List<Color> categoryGradient(AudioCategory category) {
  return switch (category) {
    AudioCategory.motivation => const [Color(0xFF5142B9), Color(0xFFB08AF4)],
    AudioCategory.sleep => const [Color(0xFF172B66), Color(0xFF795DD0)],
    AudioCategory.relaxation => const [Color(0xFF14536C), Color(0xFF45D8D1)],
    AudioCategory.focus => const [Color(0xFF193A50), Color(0xFF58B9DB)],
    AudioCategory.overthinking => const [Color(0xFF553964), Color(0xFFC487B8)],
  };
}

IconData categoryIcon(AudioCategory category) {
  return switch (category) {
    AudioCategory.motivation => Icons.bolt_rounded,
    AudioCategory.sleep => Icons.nightlight_round,
    AudioCategory.relaxation => Icons.air_rounded,
    AudioCategory.focus => Icons.center_focus_strong_rounded,
    AudioCategory.overthinking => Icons.psychology_alt_outlined,
  };
}
