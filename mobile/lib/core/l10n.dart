import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../data/app_state.dart';

extension MonerCopy on BuildContext {
  String tr(String bengali, String english) {
    final isBengali = watch<AppState>().language == 'bn';
    return isBengali ? bengali : english;
  }

  String trRead(String bengali, String english) {
    final isBengali = read<AppState>().language == 'bn';
    return isBengali ? bengali : english;
  }
}

String dateKey(DateTime value) {
  final month = value.month.toString().padLeft(2, '0');
  final day = value.day.toString().padLeft(2, '0');
  return '${value.year}-$month-$day';
}

String shortDate(DateTime value, bool bengali) {
  const englishMonths = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  const bengaliMonths = [
    'জানু',
    'ফেব',
    'মার্চ',
    'এপ্রি',
    'মে',
    'জুন',
    'জুলা',
    'আগ',
    'সেপ',
    'অক্টো',
    'নভে',
    'ডিসে',
  ];
  final months = bengali ? bengaliMonths : englishMonths;
  return '${value.day} ${months[value.month - 1]}';
}

String clockTime(DateTime value) {
  final hour = value.hour % 12 == 0 ? 12 : value.hour % 12;
  final minute = value.minute.toString().padLeft(2, '0');
  final period = value.hour < 12 ? 'AM' : 'PM';
  return '$hour:$minute $period';
}

String durationLabel(Duration value) {
  final minutes = value.inMinutes.remainder(60).toString().padLeft(2, '0');
  final seconds = value.inSeconds.remainder(60).toString().padLeft(2, '0');
  return '$minutes:$seconds';
}
