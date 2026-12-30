/// Bangla-first formatting helpers.
///
/// The app never depends on the `intl` package: dates, times, amounts and
/// counters are formatted here so every screen shows the same Bangla numerals
/// and month names.
library;

const _bnDigits = <String>['০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯'];

const _months = <String>[
  'জানুয়ারি',
  'ফেব্রুয়ারি',
  'মার্চ',
  'এপ্রিল',
  'মে',
  'জুন',
  'জুলাই',
  'আগস্ট',
  'সেপ্টেম্বর',
  'অক্টোবর',
  'নভেম্বর',
  'ডিসেম্বর',
];

const _weekdays = <String>[
  'সোমবার',
  'মঙ্গলবার',
  'বুধবার',
  'বৃহস্পতিবার',
  'শুক্রবার',
  'শনিবার',
  'রবিবার',
];

/// Converts every western digit in [input] to the Bangla equivalent.
String bnDigits(Object? input) {
  if (input == null) return '';
  final text = input.toString();
  final buffer = StringBuffer();
  for (final rune in text.runes) {
    final char = String.fromCharCode(rune);
    final index = int.tryParse(char);
    if (index != null) {
      buffer.write(_bnDigits[index]);
    } else {
      buffer.write(char);
    }
  }
  return buffer.toString();
}

String _two(int value) => value.toString().padLeft(2, '0');

/// "সকাল ১০:৩০" — the ১২-hour clock Bangladeshi patients and doctors read.
String formatTimeBn(DateTime value) {
  final hour = value.hour;
  final part = hour < 6
      ? 'রাত'
      : hour < 12
      ? 'সকাল'
      : hour < 16
      ? 'দুপুর'
      : hour < 19
      ? 'বিকাল'
      : 'রাত';
  final display = hour % 12 == 0 ? 12 : hour % 12;
  return '$part ${bnDigits(display)}:${bnDigits(_two(value.minute))}';
}

/// "১৫ জানুয়ারি ২০২৬"
String formatDateBn(DateTime value) {
  return '${bnDigits(value.day)} ${_months[value.month - 1]} ${bnDigits(value.year)}';
}

/// "১৫ জানু"
String formatDateShortBn(DateTime value) {
  final month = _months[value.month - 1];
  return '${bnDigits(value.day)} ${month.substring(0, month.length > 4 ? 4 : month.length)}';
}

/// "শুক্রবার"
String weekdayBn(DateTime value) => _weekdays[value.weekday - 1];

const _weekdayShort = <String>[
  'সোম',
  'মঙ্গল',
  'বুধ',
  'বৃহঃ',
  'শুক্র',
  'শনি',
  'রবি',
];

/// "শুক্র" — compact form for date strips.
String weekdayShortBn(DateTime value) => _weekdayShort[value.weekday - 1];

/// "১৫ জানু, সকাল ১০:৩০"
String formatDateTimeBn(DateTime value) =>
    '${formatDateShortBn(value)}, ${formatTimeBn(value)}';

/// "৳৮০০" for an amount given in minor units.
String formatTaka(int cents, {String currency = 'BDT'}) {
  final whole = cents ~/ 100;
  final fraction = cents.remainder(100);
  if (currency != 'BDT') {
    final amount = fraction == 0 ? '$whole' : '$whole.${_two(fraction)}';
    return '$currency ${bnDigits(amount)}';
  }
  final grouped = _group(whole);
  if (fraction == 0) return '৳${bnDigits(grouped)}';
  return '৳${bnDigits(grouped)}.${bnDigits(_two(fraction))}';
}

String _group(int value) {
  final digits = value.abs().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i += 1) {
    final remaining = digits.length - i;
    buffer.write(digits[i]);
    if (remaining > 1 && remaining % 3 == 1) buffer.write(',');
  }
  return '${value < 0 ? '-' : ''}$buffer';
}

/// "২ মিনিট আগে", "আজ", "গতকাল" — compact timestamps for feeds.
String relativeBn(DateTime value) {
  final now = DateTime.now();
  final difference = now.difference(value);
  if (difference.inSeconds < 60) return 'এইমাত্র';
  if (difference.inMinutes < 60) return '${bnDigits(difference.inMinutes)} মিনিট আগে';
  if (difference.inHours < 24) return '${bnDigits(difference.inHours)} ঘণ্টা আগে';
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(value.year, value.month, value.day);
  final days = today.difference(day).inDays;
  if (days == 0) return 'আজ';
  if (days == 1) return 'গতকাল';
  if (days < 7) return '${bnDigits(days)} দিন আগে';
  return formatDateShortBn(value);
}

/// "১০:৩০ – ১০:৫০"
String timeRangeBn(DateTime start, DateTime end) =>
    '${formatTimeBn(start)} – ${formatTimeBn(end)}';

/// "০২:১৫" style countdown for the consultation room.
String durationBn(Duration value) {
  final minutes = value.inMinutes.remainder(60);
  final seconds = value.inSeconds.remainder(60);
  return '${bnDigits(_two(minutes))}:${bnDigits(_two(seconds))}';
}
