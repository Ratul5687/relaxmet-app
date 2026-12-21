import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/l10n.dart';
import '../core/mood_style.dart';
import '../core/theme.dart';
import '../data/mood_controller.dart';
import '../widgets/app_ui.dart';
import '../widgets/mood_chart.dart';

const _moodEmojis = ['😣', '😔', '😐', '🙂', '😄'];

class MoodScreen extends StatefulWidget {
  const MoodScreen({super.key});

  @override
  State<MoodScreen> createState() => _MoodScreenState();
}

class _MoodScreenState extends State<MoodScreen> {
  final _note = TextEditingController();
  int? _selectedLevel;
  bool _noteSeeded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_noteSeeded) return;
    final controller = context.read<MoodController>();
    final today = controller.today;
    if (today != null) {
      _selectedLevel = today.level;
      _note.text = today.note;
    }
    _noteSeeded = true;
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _save(MoodController controller) async {
    final level = _selectedLevel;
    if (level == null) return;
    FocusScope.of(context).unfocus();
    await controller.saveMood(level, note: _note.text);
    if (!mounted) return;
    final message = controller.persistenceFailed
        ? context.trRead(
            'চেক-ইন দেখা যাচ্ছে, তবে এই ডিভাইসে সংরক্ষণ করা যায়নি।',
            'The check-in is visible, but it could not be saved on this device.',
          )
        : context.trRead(
            'আজকের মুড সংরক্ষণ হয়েছে',
            "Today's mood has been saved",
          );
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _confirmClear(MoodController controller, bool bengali) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(bengali ? 'ইতিহাস মুছে ফেলবেন?' : 'Clear mood history?'),
        content: Text(
          bengali
              ? 'এই ডিভাইসে সংরক্ষিত সব মুড চেক-ইন মুছে যাবে। এটি ফিরিয়ে আনা যাবে না।'
              : 'All mood check-ins stored on this device will be removed. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(bengali ? 'বাতিল' : 'Cancel'),
          ),
          FilledButton(
            key: const Key('mood-clear-confirm'),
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
    if (confirmed == true) {
      await controller.clearHistory();
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<MoodController>();
    final bengali = Localizations.localeOf(context).languageCode == 'bn';
    final today = controller.today;
    final average = controller.averageForLast(7);
    final total30 = controller.countForLast(30);
    final distribution = controller.distributionForLast(30);

    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('মুড ট্র্যাকার', 'Mood tracker')),
        actions: [
          PopupMenuButton<String>(
            key: const Key('mood-menu'),
            onSelected: (value) {
              if (value == 'clear') _confirmClear(controller, bengali);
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
                    _CheckInCard(
                      selectedLevel: _selectedLevel,
                      note: _note,
                      saved: today != null,
                      savedLevel: today?.level,
                      streak: controller.streak,
                      onSelect: (level) =>
                          setState(() => _selectedLevel = level),
                      onSave: () => _save(controller),
                      bengali: bengali,
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: _StatCard(
                            icon: Icons.local_fire_department_outlined,
                            value: '${controller.streak}',
                            label: context.tr('দিনের ধারা', 'Day streak'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _StatCard(
                            icon: Icons.show_chart_rounded,
                            value: average == null
                                ? '—'
                                : average.toStringAsFixed(1),
                            label: context.tr('৭ দিনের গড়', '7-day average'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _StatCard(
                            icon: Icons.event_available_outlined,
                            value: '$total30',
                            label: context.tr('৩০ দিনে', 'Last 30 days'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    _SectionCard(
                      title: context.tr('গত ৭ দিন', 'Last 7 days'),
                      trailing: Text(
                        context.tr('স্কেল: ১–৫', 'Scale: 1–5'),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      child: MoodWeekChart(
                        levels: controller.levelsForLast(7),
                        days: controller.daysForLast(7),
                        bengali: bengali,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _SectionCard(
                      title: context.tr(
                        '৩০ দিনের বিতরণ',
                        '30-day distribution',
                      ),
                      trailing: Text(
                        context.tr('$total30টি চেক-ইন', '$total30 check-ins'),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      child: MoodDistribution(
                        counts: distribution,
                        bengali: bengali,
                        total: total30,
                      ),
                    ),
                    const SizedBox(height: 22),
                    Text(
                      context.tr('সাম্প্রতিক ইতিহাস', 'Recent history'),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 10),
                    if (controller.entries.isEmpty)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(22),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.insights_outlined,
                                color: AppColors.muted,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  context.tr(
                                    'এখনো কোনো চেক-ইন নেই। আজকের অনুভূতি বেছে নিয়ে শুরু করুন।',
                                    'No check-ins yet. Choose how you feel today to begin.',
                                  ),
                                  key: const Key('mood-empty'),
                                  style: Theme.of(context).textTheme.bodyMedium,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      ...controller.entries
                          .take(10)
                          .map(
                            (entry) => Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _HistoryTile(
                                entry: entry,
                                bengali: bengali,
                              ),
                            ),
                          ),
                    const SizedBox(height: 8),
                    Text(
                      context.tr(
                        'আপনার মুড ডেটা শুধু এই ডিভাইসে সংরক্ষিত থাকে। এটি চিকিৎসা নির্ণয় নয়।',
                        'Your mood data is stored only on this device. This is not a medical diagnosis.',
                      ),
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(height: 1.5),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

class _CheckInCard extends StatelessWidget {
  const _CheckInCard({
    required this.selectedLevel,
    required this.note,
    required this.saved,
    required this.savedLevel,
    required this.streak,
    required this.onSelect,
    required this.onSave,
    required this.bengali,
  });

  final int? selectedLevel;
  final TextEditingController note;
  final bool saved;
  final int? savedLevel;
  final int streak;
  final ValueChanged<int> onSelect;
  final VoidCallback onSave;
  final bool bengali;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF29265F), Color(0xFF1A2D54), AppColors.navy],
        ),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: AppColors.lavender.withValues(alpha: 0.25)),
        boxShadow: [
          BoxShadow(
            color: AppColors.lavender.withValues(alpha: 0.16),
            blurRadius: 30,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  context.tr('আজ কেমন লাগছে?', 'How do you feel today?'),
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(color: Colors.white),
                ),
              ),
              if (streak > 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.local_fire_department_rounded,
                        size: 15,
                        color: Color(0xFFFFD8A8),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '$streak',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              for (var level = 1; level <= 5; level++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: _MoodOption(
                      level: level,
                      label: moodLabel(level, bengali),
                      selected: selectedLevel == level,
                      onTap: () => onSelect(level),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 18),
          TextField(
            key: const Key('mood-note'),
            controller: note,
            maxLines: 2,
            maxLength: 180,
            style: const TextStyle(color: Colors.white, fontSize: 14),
            cursorColor: Colors.white,
            decoration: InputDecoration(
              counterStyle: const TextStyle(
                color: Colors.white54,
                fontSize: 11,
              ),
              hintText: context.tr(
                'চাইলে লিখে রাখুন কেন এমন লাগছে…',
                'Optionally note what is behind this feeling…',
              ),
              hintStyle: const TextStyle(color: Colors.white60, fontSize: 13),
              filled: true,
              fillColor: Colors.white.withValues(alpha: 0.1),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 14,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Colors.white24),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: AppColors.cyan, width: 1.5),
              ),
            ),
          ),
          const SizedBox(height: 4),
          GradientButton(
            key: const Key('mood-save'),
            onPressed: selectedLevel == null ? null : onSave,
            child: Text(
              selectedLevel == null
                  ? context.tr('একটি মুড বেছে নিন', 'Select a mood first')
                  : saved
                  ? context.tr('আজকের মুড আপডেট করুন', "Update today's mood")
                  : context.tr('সংরক্ষণ করুন', 'Save check-in'),
            ),
          ),
          if (saved && savedLevel != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(
                  Icons.check_circle_rounded,
                  color: Color(0xFFBFEBDD),
                  size: 17,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    context.tr(
                          'আজকের চেক-ইন সংরক্ষিত · ',
                          "Checked in today · ",
                        ) +
                        moodLabel(savedLevel!, bengali),
                    key: const Key('mood-saved-label'),
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _MoodOption extends StatelessWidget {
  const _MoodOption({
    required this.level,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final int level;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        key: Key('mood-option-$level'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 1),
          decoration: BoxDecoration(
            color: selected ? null : Colors.white.withValues(alpha: 0.045),
            gradient: selected
                ? LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      AppColors.cyan.withValues(alpha: 0.24),
                      AppColors.lavender.withValues(alpha: 0.22),
                    ],
                  )
                : null,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected
                  ? AppColors.cyan.withValues(alpha: 0.9)
                  : Colors.white.withValues(alpha: 0.07),
              width: 1.3,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: AppColors.cyan.withValues(alpha: 0.18),
                      blurRadius: 18,
                    ),
                  ]
                : null,
          ),
          child: Column(
            children: [
              Text(
                _moodEmojis[level - 1],
                style: const TextStyle(fontSize: 27),
              ),
              const SizedBox(height: 5),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected ? Colors.white : Colors.white60,
                  fontSize: 9.5,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      radius: 20,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
      color: AppColors.card.withValues(alpha: 0.78),
      child: Column(
        children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppColors.cyan.withValues(alpha: 0.16),
                  AppColors.lavender.withValues(alpha: 0.16),
                ],
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 19, color: AppColors.cyan),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10.5,
              height: 1.3,
              color: AppColors.muted,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child, this.trailing});

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      radius: 24,
      padding: const EdgeInsets.all(18),
      color: AppColors.card.withValues(alpha: 0.82),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({required this.entry, required this.bengali});

  final MoodEntry entry;
  final bool bengali;

  @override
  Widget build(BuildContext context) {
    final parsed = DateTime.tryParse(entry.dateKey);
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: moodColor(entry.level).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                moodIcon(entry.level),
                size: 20,
                color: moodColor(entry.level),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        parsed == null
                            ? entry.dateKey
                            : shortDate(parsed, bengali),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.muted,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        moodLabel(entry.level, bengali),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: moodColor(entry.level),
                        ),
                      ),
                    ],
                  ),
                  if (entry.note.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(
                      entry.note,
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.4,
                        color: AppColors.ink,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
