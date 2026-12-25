import 'package:flutter/material.dart';

import '../core/mood_style.dart';
import '../core/theme.dart';

const _bengaliWeekdays = {
  DateTime.monday: 'সোম',
  DateTime.tuesday: 'মঙ্গল',
  DateTime.wednesday: 'বুধ',
  DateTime.thursday: 'বৃহ',
  DateTime.friday: 'শুক্র',
  DateTime.saturday: 'শনি',
  DateTime.sunday: 'রবি',
};

const _englishWeekdays = {
  DateTime.monday: 'Mon',
  DateTime.tuesday: 'Tue',
  DateTime.wednesday: 'Wed',
  DateTime.thursday: 'Thu',
  DateTime.friday: 'Fri',
  DateTime.saturday: 'Sat',
  DateTime.sunday: 'Sun',
};

class MoodWeekChart extends StatelessWidget {
  const MoodWeekChart({
    super.key,
    required this.levels,
    required this.days,
    required this.bengali,
  });

  final List<int?> levels;
  final List<DateTime> days;
  final bool bengali;

  @override
  Widget build(BuildContext context) {
    final labels = bengali ? _bengaliWeekdays : _englishWeekdays;
    return SizedBox(
      height: 166,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: List.generate(levels.length, (index) {
          final level = levels[index];
          final day = days[index];
          final isToday = index == levels.length - 1;
          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      level == null ? '—' : '$level',
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: level == null
                            ? AppColors.muted
                            : moodColor(level),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    height: 104,
                    alignment: Alignment.bottomCenter,
                    decoration: BoxDecoration(
                      color: AppColors.softFill,
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(color: AppColors.line),
                    ),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 320),
                      curve: Curves.easeOutCubic,
                      width: double.infinity,
                      height: level == null ? 5 : 104 * (level / 5),
                      decoration: BoxDecoration(
                        color: level == null ? AppColors.line : null,
                        gradient: level == null
                            ? null
                            : const LinearGradient(
                                begin: Alignment.bottomCenter,
                                end: Alignment.topCenter,
                                colors: [
                                  AppColors.tealDark,
                                  AppColors.teal,
                                  AppColors.jade,
                                ],
                              ),
                        borderRadius: BorderRadius.circular(11),
                        boxShadow: level == null
                            ? null
                            : [
                                BoxShadow(
                                  color: AppColors.teal.withValues(alpha: 0.22),
                                  blurRadius: 13,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 7),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      labels[day.weekday] ?? '',
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: isToday ? FontWeight.w800 : FontWeight.w500,
                        color: isToday ? AppColors.teal : AppColors.muted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }
}

class MoodDistribution extends StatelessWidget {
  const MoodDistribution({
    super.key,
    required this.counts,
    required this.bengali,
    required this.total,
  });

  final Map<int, int> counts;
  final bool bengali;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var level = 5; level >= 1; level--)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                Icon(moodIcon(level), size: 18, color: moodColor(level)),
                const SizedBox(width: 8),
                SizedBox(
                  width: bengali ? 78 : 74,
                  child: Text(
                    moodLabel(level, bengali),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.ink,
                    ),
                  ),
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final fraction = total == 0
                          ? 0.0
                          : (counts[level] ?? 0) / total;
                      return Container(
                        height: 10,
                        decoration: BoxDecoration(
                          color: AppColors.softFill,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.line),
                        ),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 320),
                            curve: Curves.easeOutCubic,
                            width: constraints.maxWidth * fraction,
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [AppColors.teal, AppColors.jade],
                              ),
                              borderRadius: BorderRadius.circular(7),
                              boxShadow: fraction == 0
                                  ? null
                                  : [
                                      BoxShadow(
                                        color: AppColors.teal.withValues(
                                          alpha: 0.2,
                                        ),
                                        blurRadius: 10,
                                      ),
                                    ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 18,
                  child: Text(
                    '${counts[level] ?? 0}',
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.muted,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
