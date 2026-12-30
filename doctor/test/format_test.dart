import 'package:flutter_test/flutter_test.dart';
import 'package:relaxmet_doctor/l10n/bn_format.dart';

void main() {
  group('Bangla digits and money', () {
    test('converts every western digit', () {
      expect(bnDigits('2026'), '২০২৬');
      expect(bnDigits('Room 12B'), 'Room ১২B');
      expect(bnDigits(null), '');
    });

    test('formats taka with grouping and paisa', () {
      expect(formatTaka(0), '৳০');
      expect(formatTaka(50000), '৳৫০০');
      expect(formatTaka(1234567), '৳১২,৩৪৫.৬৭');
      expect(formatTaka(100, currency: 'USD'), 'USD ১');
    });
  });

  group('Bangla dates', () {
    test('formats a full date with the Bangla month name', () {
      expect(formatDateBn(DateTime(2026, 1, 15)), '১৫ জানুয়ারি ২০২৬');
      expect(formatDateBn(DateTime(2026, 12, 1)), '১ ডিসেম্বর ২০২৬');
    });

    test('formats a 12 hour clock with the right part of day', () {
      expect(formatTimeBn(DateTime(2026, 1, 15, 10, 30)), 'সকাল ১০:৩০');
      expect(formatTimeBn(DateTime(2026, 1, 15, 15, 5)), 'দুপুর ৩:০৫');
      expect(formatTimeBn(DateTime(2026, 1, 15, 0, 15)), 'রাত ১২:১৫');
    });

    test('uses short weekday labels that never split a conjunct', () {
      final friday = DateTime(2026, 1, 2);
      expect(weekdayShortBn(friday), 'শুক্র');
      expect(weekdayBn(friday), 'শুক্রবার');
    });

    test('describes recent activity relative to now', () {
      final now = DateTime.now();
      expect(relativeBn(now.subtract(const Duration(seconds: 5))), 'এইমাত্র');
      expect(
        relativeBn(now.subtract(const Duration(minutes: 3))),
        '৩ মিনিট আগে',
      );
    });
  });
}
