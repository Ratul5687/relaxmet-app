import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../data/app_state.dart';
import '../widgets/account_tiles.dart';
import '../widgets/app_ui.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _confirmDelete(BuildContext context, AppState state) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          dialogContext.read<AppState>().language == 'bn'
              ? 'অ্যাকাউন্ট মুছে ফেলবেন?'
              : 'Delete this account?',
        ),
        content: Text(
          dialogContext.read<AppState>().language == 'bn'
              ? 'এই ডিভাইস থেকে আপনার অ্যাকাউন্ট, প্রোফাইল তথ্য ও নোটিফিকেশন পছন্দ স্থায়ীভাবে মুছে যাবে। এই কাজটি ফিরিয়ে আনা যাবে না।'
              : 'Your account, profile details, and notification preferences will be permanently removed from this device. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(
              dialogContext.read<AppState>().language == 'bn'
                  ? 'বাতিল'
                  : 'Cancel',
            ),
          ),
          FilledButton(
            key: const Key('delete-account-confirm'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.coral,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              dialogContext.read<AppState>().language == 'bn'
                  ? 'মুছে ফেলুন'
                  : 'Delete',
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await state.deleteAccount();
    if (context.mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final bengali = state.language == 'bn';
    return Scaffold(
      key: const Key('settings-screen'),
      appBar: AppBar(title: Text(context.tr('সেটিংস', 'Settings'))),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              const SectionLabel('LANGUAGE · ভাষা'),
              GlassPanel(
                padding: EdgeInsets.zero,
                radius: 22,
                child: Column(
                  children: [
                    _LanguageTile(
                      tileKey: 'settings-language-bn',
                      title: 'বাংলা',
                      subtitle: 'Bengali',
                      selected: state.language == 'bn',
                      onTap: () => state.setLanguage('bn'),
                    ),
                    const Divider(indent: 72, endIndent: 16),
                    _LanguageTile(
                      tileKey: 'settings-language-en',
                      title: 'English',
                      subtitle: 'ইংরেজি',
                      selected: state.language == 'en',
                      onTap: () => state.setLanguage('en'),
                    ),
                  ],
                ),
              ),
              const SectionLabel('NOTIFICATIONS · নোটিফিকেশন'),
              GlassPanel(
                padding: EdgeInsets.zero,
                radius: 22,
                child: Column(
                  children: [
                    _NotificationSwitch(
                      settingKey: 'mood_reminder',
                      icon: Icons.mood_outlined,
                      title: bengali
                          ? 'দৈনিক মুড রিমাইন্ডার'
                          : 'Daily mood reminder',
                      subtitle: bengali
                          ? 'প্রতিদিন নিজের অনুভূতি লিখতে মনে করিয়ে দেবে'
                          : 'A daily nudge to check in with yourself',
                      enabled: state.notificationEnabled('mood_reminder'),
                      onChanged: (value) =>
                          state.setNotification('mood_reminder', value),
                    ),
                    const Divider(indent: 72, endIndent: 16),
                    _NotificationSwitch(
                      settingKey: 'audio_reminder',
                      icon: Icons.headphones_outlined,
                      title: bengali
                          ? 'অডিও সেশন রিমাইন্ডার'
                          : 'Audio session reminder',
                      subtitle: bengali
                          ? 'শিথিলকরণ বা ঘুমের অডিওর জন্য'
                          : 'For relaxation or sleep audio',
                      enabled: state.notificationEnabled('audio_reminder'),
                      onChanged: (value) =>
                          state.setNotification('audio_reminder', value),
                    ),
                    const Divider(indent: 72, endIndent: 16),
                    _NotificationSwitch(
                      settingKey: 'appointment_reminder',
                      icon: Icons.event_available_outlined,
                      title: bengali
                          ? 'অ্যাপয়েন্টমেন্ট রিমাইন্ডার'
                          : 'Appointment reminder',
                      subtitle: bengali
                          ? 'পরামর্শের সময়ের আগে জানিয়ে দেবে'
                          : 'Remind you before a consultation',
                      enabled: state.notificationEnabled(
                        'appointment_reminder',
                      ),
                      onChanged: (value) =>
                          state.setNotification('appointment_reminder', value),
                    ),
                    const Divider(indent: 72, endIndent: 16),
                    _NotificationSwitch(
                      settingKey: 'weekly_report',
                      icon: Icons.insights_outlined,
                      title: bengali
                          ? 'সাপ্তাহিক সারসংক্ষেপ'
                          : 'Weekly summary',
                      subtitle: bengali
                          ? 'সপ্তাহের মুড ও অভ্যাসের সারসংক্ষেপ'
                          : 'A weekly overview of mood and habits',
                      enabled: state.notificationEnabled('weekly_report'),
                      onChanged: (value) =>
                          state.setNotification('weekly_report', value),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              GlassPanel(
                padding: const EdgeInsets.all(16),
                radius: 18,
                color: AppColors.amber.withValues(alpha: 0.045),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: AppColors.amber.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.notifications_off_outlined,
                        size: 20,
                        color: AppColors.amber,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        bengali
                            ? 'এই পছন্দগুলি শুধু এই ডিভাইসে সংরক্ষিত হয়। পুশ নোটিফিকেশন সেবা (FCM) এখনো সংযুক্ত নয়, তাই বর্তমানে কোনো নোটিফিকেশন পাঠানো হয় না।'
                            : 'These preferences are stored only on this device. Push notification service (FCM) is not connected, so no notifications are sent yet.',
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(height: 1.55),
                      ),
                    ),
                  ],
                ),
              ),
              const SectionLabel('PRIVACY · গোপনীয়তা'),
              GlassPanel(
                padding: const EdgeInsets.all(19),
                radius: 22,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AppColors.cyan.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: const Icon(
                            Icons.shield_outlined,
                            color: AppColors.cyan,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            bengali ? 'লোকাল ডেটা' : 'Local data',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        StatusPill(
                          label: bengali ? 'এই ডিভাইসে' : 'On this device',
                          color: AppColors.lavender,
                        ),
                      ],
                    ),
                    const SizedBox(height: 13),
                    Text(
                      bengali
                          ? 'আপনার প্রোফাইল ও পছন্দ এই ডিভাইসে সংরক্ষিত। পাসওয়ার্ড হ্যাশ আকারে ডিভাইসের সিকিউর স্টোরেজে রাখা হয়। কোনো অ্যাডমিন আপনার ব্যক্তিগত তথ্য দেখতে পারে না।'
                          : 'Your profile and preferences are stored on this device. Passwords are kept as hashes in device secure storage. No administrator can read your personal data.',
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(height: 1.55),
                    ),
                  ],
                ),
              ),
              if (!state.isGuest) ...[
                const SectionLabel('DATA · ডেটা'),
                AccountActionTile(
                  key: const Key('delete-account-tile'),
                  icon: Icons.delete_outline_rounded,
                  title: bengali ? 'অ্যাকাউন্ট মুছে ফেলুন' : 'Delete account',
                  subtitle: bengali
                      ? 'এই ডিভাইস থেকে স্থায়ীভাবে সব তথ্য মুছে ফেলুন'
                      : 'Permanently remove this account from the device',
                  destructive: true,
                  onTap: () => _confirmDelete(context, state),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _LanguageTile extends StatelessWidget {
  const _LanguageTile({
    required this.tileKey,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final String tileKey;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      key: Key(tileKey),
      onTap: onTap,
      selected: selected,
      selectedTileColor: AppColors.cyan.withValues(alpha: 0.045),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: (selected ? AppColors.cyan : AppColors.lavender).withValues(
            alpha: 0.1,
          ),
          borderRadius: BorderRadius.circular(13),
        ),
        child: Icon(
          Icons.translate_rounded,
          size: 21,
          color: selected ? AppColors.cyan : AppColors.lavender,
        ),
      ),
      title: Text(title, style: Theme.of(context).textTheme.titleMedium),
      subtitle: Text(subtitle),
      trailing: Icon(
        selected ? Icons.check_circle_rounded : Icons.circle_outlined,
        color: selected ? AppColors.cyan : AppColors.line,
      ),
    );
  }
}

class _NotificationSwitch extends StatelessWidget {
  const _NotificationSwitch({
    required this.settingKey,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.enabled,
    required this.onChanged,
  });

  final String settingKey;
  final IconData icon;
  final String title;
  final String subtitle;
  final bool enabled;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      key: Key('notif-$settingKey'),
      value: enabled,
      onChanged: onChanged,
      activeThumbColor: AppColors.cyan,
      activeTrackColor: AppColors.cyan.withValues(alpha: 0.24),
      inactiveThumbColor: AppColors.muted,
      inactiveTrackColor: AppColors.navySoft,
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
      secondary: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: AppColors.lavender.withValues(alpha: 0.09),
          borderRadius: BorderRadius.circular(13),
        ),
        child: Icon(icon, color: AppColors.lavender, size: 21),
      ),
      title: Text(
        title,
        style: Theme.of(context).textTheme.titleMedium
            ?.copyWith(fontSize: 13.5),
      ),
      subtitle: Text(
        subtitle,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(height: 1.45),
      ),
    );
  }
}
