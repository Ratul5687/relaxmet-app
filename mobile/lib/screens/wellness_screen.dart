import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../data/wellness_catalog.dart';
import '../data/wellness_controller.dart';
import '../widgets/app_ui.dart';
import '../widgets/remote_content_status.dart';
import 'wellness_session_screen.dart';

class WellnessScreen extends StatelessWidget {
  const WellnessScreen({super.key});

  Future<void> _confirmClear(
    BuildContext context,
    WellnessController controller,
    bool bengali,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          bengali ? 'ইতিহাস মুছে ফেলবেন?' : 'Clear practice history?',
        ),
        content: Text(
          bengali ? 'এই ডিভাইসে সংরক্ষিত সব সম্পন্ন সেশনের তথ্য মুছে যাবে।' : 'All completed session records stored on this device will be removed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(bengali ? 'বাতিল' : 'Cancel'),
          ),
          FilledButton(
            key: const Key('wellness-clear-confirm'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.coral,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(bengali ? 'মুছে ফেলুন' : 'Clear'),
          ),
        ],
      ),
    );
    if (confirmed == true) await controller.clearHistory();
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<WellnessController>();
    final bengali = Localizations.localeOf(context).languageCode == 'bn';
    final breathing = controller.activities
        .where((activity) => activity.kind == WellnessKind.breathing)
        .toList();
    final grounding = controller.activities
        .where((activity) => activity.kind == WellnessKind.grounding)
        .toList();

    return Scaffold(
      key: const Key('wellness-screen'),
      appBar: AppBar(
        title: Text(context.tr('শ্বাস ও শিথিলতা', 'Breathing & calm')),
        actions: [
          PopupMenuButton<String>(
            key: const Key('wellness-menu'),
            enabled: controller.records.isNotEmpty,
            onSelected: (value) {
              if (value == 'clear') _confirmClear(context, controller, bengali);
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'clear',
                child: Text(
                  context.trRead('ইতিহাস মুছে ফেলুন', 'Clear history'),
                ),
              ),
            ],
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: controller.isLoading
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                  children: [
                    const RemoteContentStatus(),
                    _Hero(
                      sessions: controller.totalSessions,
                      minutes: controller.totalMinutes,
                      streak: controller.streak,
                    ),
                    const SizedBox(height: 24),
                    _SectionTitle(
                      title: context.tr(
                        'শ্বাস-ব্যায়াম',
                        'Breathing exercises',
                      ),
                      note: context.tr(
                        '${breathing.length}টি অনুশীলন',
                        '${breathing.length} practices',
                      ),
                    ),
                    const SizedBox(height: 10),
                    for (final activity in breathing)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _ActivityCard(
                          activity: activity,
                          count: controller.countFor(activity.id),
                          bengali: bengali,
                        ),
                      ),
                    const SizedBox(height: 14),
                    _SectionTitle(
                      title: context.tr('গ্রাউন্ডিং', 'Grounding'),
                      note: context.tr(
                        '${grounding.length}টি অনুশীলন',
                        '${grounding.length} practices',
                      ),
                    ),
                    const SizedBox(height: 10),
                    for (final activity in grounding)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _ActivityCard(
                          activity: activity,
                          count: controller.countFor(activity.id),
                          bengali: bengali,
                        ),
                      ),
                    const SizedBox(height: 18),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.shield_outlined,
                              size: 20,
                              color: AppColors.pine,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                context.tr(
                                  'এই অনুশীলনগুলো শিথিলতার সহায়ক, চিকিৎসা বা থেরাপির বিকল্প নয়। শ্বাসকষ্ট, বুকে ব্যথা বা মাথা ঘোরা হলে সাথে সাথে থামুন।',
                                  'These practices support relaxation; they are not medical treatment or therapy. Stop immediately if you feel breathless, chest pain, or dizziness.',
                                ),
                                key: const Key('wellness-disclaimer'),
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      context.tr(
                        'সম্পন্ন সেশনের তথ্য শুধু এই ডিভাইসে সংরক্ষিত থাকে।',
                        'Completed session records stay only on this device.',
                      ),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({
    required this.sessions,
    required this.minutes,
    required this.streak,
  });

  final int sessions;
  final int minutes;
  final int streak;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: AppColors.lavender.withValues(alpha: 0.28)),
        boxShadow: [
          BoxShadow(
            color: AppColors.lavender.withValues(alpha: 0.16),
            blurRadius: 30,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(29),
        child: Stack(
          children: [
            Positioned.fill(
              child: Image.asset(
                'assets/images/night_lake.jpg',
                fit: BoxFit.cover,
                alignment: const Alignment(0, 0.35),
              ),
            ),
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xF2050F20),
                      Color(0xDC10233D),
                      Color(0xE52A2454),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            StatusPill(
                              label: context.tr(
                                'এক মিনিট থামুন',
                                'Pause for a minute',
                              ),
                              icon: Icons.air_rounded,
                            ),
                            const SizedBox(height: 13),
                            Text(
                              context.tr(
                                'আমার ওয়েলনেস যাত্রা',
                                'My Wellness Journey',
                              ),
                              style: Theme.of(context).textTheme.headlineSmall
                                  ?.copyWith(
                                    color: Colors.white,
                                    fontSize: 24,
                                    letterSpacing: -0.35,
                                  ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              context.tr(
                                'শ্বাস ধীর হলে মনও ধীর হয়।',
                                'When the breath slows, the mind follows.',
                              ),
                              style: const TextStyle(
                                color: AppColors.muted,
                                fontSize: 11.5,
                                height: 1.45,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      SizedBox(
                        width: 92,
                        height: 92,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Container(
                              width: 92,
                              height: 92,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: AppColors.navy.withValues(alpha: 0.5),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppColors.lavender.withValues(
                                      alpha: 0.22,
                                    ),
                                    blurRadius: 24,
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(
                              width: 92,
                              height: 92,
                              child: CircularProgressIndicator(
                                value: (streak / 7).clamp(0.0, 1.0),
                                strokeWidth: 5,
                                backgroundColor: Colors.white.withValues(
                                  alpha: 0.12,
                                ),
                                color: AppColors.cyan,
                              ),
                            ),
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '$streak',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 25,
                                    fontWeight: FontWeight.w900,
                                    height: 1,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  context.tr('দিনের ধারা', 'day streak'),
                                  style: const TextStyle(
                                    color: AppColors.muted,
                                    fontSize: 8.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  Row(
                    children: [
                      _HeroStat(
                        value: '$sessions',
                        label: context.tr('সেশন', 'Sessions'),
                      ),
                      const SizedBox(width: 9),
                      _HeroStat(
                        value: '$minutes',
                        label: context.tr('মিনিট', 'Minutes'),
                      ),
                      const SizedBox(width: 9),
                      _HeroStat(
                        value: '$streak',
                        label: context.tr('দিনের ধারা', 'Day streak'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 4),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              AppColors.cyan.withValues(alpha: 0.1),
              AppColors.lavender.withValues(alpha: 0.1),
            ],
          ),
          color: AppColors.navy.withValues(alpha: 0.3),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70, fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.note});

  final String title;
  final String note;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(title, style: Theme.of(context).textTheme.titleMedium),
        ),
        Text(note, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}

class _ActivityCard extends StatelessWidget {
  const _ActivityCard({
    required this.activity,
    required this.count,
    required this.bengali,
  });

  final WellnessActivity activity;
  final int count;
  final bool bengali;

  @override
  Widget build(BuildContext context) {
    final isBreathing = activity.kind == WellnessKind.breathing;
    return GlassPanel(
      key: Key('wellness-activity-${activity.id}'),
      radius: 22,
      padding: const EdgeInsets.all(17),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          AppColors.card.withValues(alpha: 0.94),
          AppColors.navySoft.withValues(alpha: 0.88),
        ],
      ),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => WellnessSessionScreen(activity: activity),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  AppColors.cyan.withValues(alpha: 0.22),
                  AppColors.lavender.withValues(alpha: 0.2),
                ],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.cyan.withValues(alpha: 0.16)),
            ),
            child: Icon(
              isBreathing ? Icons.air_rounded : Icons.spa_rounded,
              color: isBreathing ? AppColors.cyan : AppColors.lavender,
              size: 23,
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        activity.title(bengali),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Icon(
                      Icons.arrow_forward_rounded,
                      size: 18,
                      color: AppColors.cyan,
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  activity.description(bengali),
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(fontSize: 12.5),
                ),
                const SizedBox(height: 11),
                Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: [
                    _MetaChip(
                      icon: Icons.schedule_rounded,
                      label: context.tr(
                        '${activity.totalMinutes} মিনিট',
                        '${activity.totalMinutes} min',
                      ),
                    ),
                    _MetaChip(
                      icon: Icons.repeat_rounded,
                      label: isBreathing
                          ? context.tr(
                              '${activity.cycles} চক্র',
                              '${activity.cycles} cycles',
                            )
                          : context.tr(
                              '${activity.phases.length} ধাপ',
                              '${activity.phases.length} steps',
                            ),
                    ),
                    if (count > 0)
                      _MetaChip(
                        icon: Icons.check_circle_outline_rounded,
                        label: context.tr(
                          '$count বার সম্পন্ন',
                          'Done $count times',
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.midnight.withValues(alpha: 0.28),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.line.withValues(alpha: 0.65)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: AppColors.cyan),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(fontSize: 10, color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}
