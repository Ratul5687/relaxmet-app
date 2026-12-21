import 'package:flutter/foundation.dart';

enum WellnessKind { breathing, grounding }

@immutable
class WellnessPhase {
  const WellnessPhase({
    required this.labelBn,
    required this.labelEn,
    required this.seconds,
    this.hintBn = '',
    this.hintEn = '',
    this.breathScale = 1,
  });

  final String labelBn;
  final String labelEn;
  final int seconds;
  final String hintBn;
  final String hintEn;

  /// Target size of the breathing circle for this phase.
  final double breathScale;

  String label(bool bengali) => bengali ? labelBn : labelEn;

  String hint(bool bengali) => bengali ? hintBn : hintEn;

  Duration get duration => Duration(seconds: seconds);
}

@immutable
class WellnessActivity {
  const WellnessActivity({
    required this.id,
    required this.titleBn,
    required this.titleEn,
    required this.descriptionBn,
    required this.descriptionEn,
    required this.kind,
    required this.phases,
    this.cycles = 1,
  });

  final String id;
  final String titleBn;
  final String titleEn;
  final String descriptionBn;
  final String descriptionEn;
  final WellnessKind kind;
  final List<WellnessPhase> phases;
  final int cycles;

  String title(bool bengali) => bengali ? titleBn : titleEn;

  String description(bool bengali) => bengali ? descriptionBn : descriptionEn;

  int get cycleSeconds =>
      phases.fold(0, (total, phase) => total + phase.seconds);

  int get totalSeconds => cycleSeconds * cycles;

  int get totalMinutes => (totalSeconds / 60).ceil();
}

const _inhale = WellnessPhase(
  labelBn: 'শ্বাস নিন',
  labelEn: 'Breathe in',
  seconds: 4,
);

const _exhale = WellnessPhase(
  labelBn: 'ছাড়ুন',
  labelEn: 'Breathe out',
  seconds: 6,
  breathScale: 0.72,
);

const boxBreathing = WellnessActivity(
  id: 'box_breathing',
  titleBn: 'বক্স শ্বাস',
  titleEn: 'Box breathing',
  descriptionBn: '৪–৪–৪–৪ ছন্দে শ্বাস। চাপ কমাতে ও মন ফেরাতে সহায়ক।',
  descriptionEn:
      'A steady 4–4–4–4 rhythm to ease pressure and settle the mind.',
  kind: WellnessKind.breathing,
  phases: [
    WellnessPhase(labelBn: 'শ্বাস নিন', labelEn: 'Breathe in', seconds: 4),
    WellnessPhase(labelBn: 'ধরে রাখুন', labelEn: 'Hold', seconds: 4),
    WellnessPhase(
      labelBn: 'ছাড়ুন',
      labelEn: 'Breathe out',
      seconds: 4,
      breathScale: 0.72,
    ),
    WellnessPhase(
      labelBn: 'বিরতি',
      labelEn: 'Rest',
      seconds: 4,
      breathScale: 0.72,
    ),
  ],
  cycles: 6,
);

const calmBreathing = WellnessActivity(
  id: 'calm_breathing',
  titleBn: 'শান্ত শ্বাস',
  titleEn: 'Calm breathing',
  descriptionBn: 'লম্বা শ্বাস ছাড়া। শরীর ধীরে শান্ত হতে শুরু করে।',
  descriptionEn: 'A longer out-breath to help the body slow down.',
  kind: WellnessKind.breathing,
  phases: [_inhale, _exhale],
  cycles: 10,
);

const deepRelief = WellnessActivity(
  id: 'deep_relief',
  titleBn: 'গভীর শিথিলতা',
  titleEn: 'Deep relief',
  descriptionBn: '৪–৭–৮ ছন্দ। ঘুমের আগে বা দুশ্চিন্তার সময়ে চেষ্টা করুন।',
  descriptionEn: 'A 4–7–8 rhythm, useful before sleep or during worry.',
  kind: WellnessKind.breathing,
  phases: [
    WellnessPhase(labelBn: 'শ্বাস নিন', labelEn: 'Breathe in', seconds: 4),
    WellnessPhase(labelBn: 'ধরে রাখুন', labelEn: 'Hold', seconds: 7),
    WellnessPhase(
      labelBn: 'ছাড়ুন',
      labelEn: 'Breathe out',
      seconds: 8,
      breathScale: 0.72,
    ),
  ],
  cycles: 6,
);

const grounding54321 = WellnessActivity(
  id: 'grounding_54321',
  titleBn: '৫-৪-৩-২-১ গ্রাউন্ডিং',
  titleEn: '5-4-3-2-1 grounding',
  descriptionBn:
      'ইন্দ্রিয় দিয়ে এই মুহূর্তে ফিরে আসার একটি ধাপে ধাপে অনুশীলন।',
  descriptionEn:
      'A step-by-step practice to return to the present through your senses.',
  kind: WellnessKind.grounding,
  phases: [
    WellnessPhase(
      labelBn: '৫টি জিনিস দেখুন',
      labelEn: 'Notice 5 things',
      seconds: 45,
      hintBn: 'ঘরের পাঁচটি জিনিস মন দিয়ে দেখুন — রং, আকৃতি, আলো।',
      hintEn: 'Look slowly at five things around you — colour, shape, light.',
    ),
    WellnessPhase(
      labelBn: '৪টি জিনিস স্পর্শ করুন',
      labelEn: 'Feel 4 things',
      seconds: 45,
      hintBn: 'চেয়ার, কাপড়, টেবিল — চারটি জিনিসের স্পর্শ অনুভব করুন।',
      hintEn: 'Chair, cloth, table — feel the texture of four things.',
    ),
    WellnessPhase(
      labelBn: '৩টি শব্দ শুনুন',
      labelEn: 'Hear 3 sounds',
      seconds: 45,
      hintBn: 'কাছের ও দূরের তিনটি শব্দ আলাদা করে শুনুন।',
      hintEn: 'Listen for three sounds, near and far.',
    ),
    WellnessPhase(
      labelBn: '২টি গন্ধ খুঁজুন',
      labelEn: 'Find 2 smells',
      seconds: 45,
      hintBn: 'চারপাশের গন্ধ লক্ষ্য করুন; না পেলে শ্বাসের বাতাসও যথেষ্ট।',
      hintEn: 'Notice any scent; if none, the air you breathe is enough.',
    ),
    WellnessPhase(
      labelBn: '১টি ভালো কথা নিজেকে বলুন',
      labelEn: 'Say one kind thing',
      seconds: 45,
      hintBn: 'নিজেকে বলুন: "এই মুহূর্তে আমি নিরাপদ, আমি চেষ্টা করছি।"',
      hintEn: 'Tell yourself: "Right now I am safe, and I am trying."',
    ),
  ],
);

const demoWellnessCatalog = [
  boxBreathing,
  calmBreathing,
  deepRelief,
  grounding54321,
];
