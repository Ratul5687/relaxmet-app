import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/bn_format.dart';
import '../models/doctor_profile.dart';
import '../services/auth_service.dart';
import '../services/doctor_repository.dart';
import '../services/push_service.dart';
import '../theme.dart';
import '../widgets/app_widgets.dart';
import '../widgets/doctor_logo.dart';
import 'profile_screen.dart';

/// Settings: presence, consult fee, password, notification permission and the
/// account actions. Every switch writes to Firestore or the OS, never to a local
/// pretend-state.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.profile,
    required this.repository,
  });

  final DoctorProfile profile;
  final DoctorRepository repository;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late String _status = widget.profile.onlineStatus;
  bool _savingStatus = false;
  bool _savingFee = false;
  NotificationSettings? _notificationSettings;

  @override
  void initState() {
    super.initState();
    _loadNotificationSettings();
  }

  Future<void> _loadNotificationSettings() async {
    try {
      final settings =
          await FirebaseMessaging.instance.getNotificationSettings();
      if (!mounted) return;
      setState(() => _notificationSettings = settings);
    } catch (_) {
      // Without Play services the OS settings are simply unavailable.
    }
  }

  Future<void> _setStatus(String status) async {
    final previous = _status;
    setState(() {
      _status = status;
      _savingStatus = true;
    });
    try {
      await widget.repository.setOnlineStatus(widget.profile.userId, status);
      if (!mounted) return;
      setState(() => _savingStatus = false);
      showAppSnack(
        context,
        'অবস্থা: ${DoctorProfile.onlineStatusLabelBn(status)}',
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _status = previous;
        _savingStatus = false;
      });
      showAppSnack(context, dataErrorMessage(error), error: true);
    }
  }

  Future<void> _editFee() async {
    final controller = TextEditingController(
      text: (widget.profile.consultationFeeCents ~/ 100).toString(),
    );
    final value = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(
          'কনসালটেশন ফি',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(
            prefixText: '৳ ',
            hintText: '৫০০',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('বাতিল'),
          ),
          TextButton(
            onPressed: () {
              final parsed = int.tryParse(controller.text.trim());
              if (parsed == null || parsed < 0) return;
              Navigator.of(context).pop(parsed);
            },
            child: const Text('সংরক্ষণ'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (value == null || !mounted) return;
    setState(() => _savingFee = true);
    try {
      await widget.repository.saveProfile(
        widget.profile.copyWith(consultationFeeCents: value * 100),
      );
      if (!mounted) return;
      showAppSnack(context, 'ফি আপডেট হয়েছে: ${formatTaka(value * 100)}');
    } catch (error) {
      if (!mounted) return;
      showAppSnack(context, dataErrorMessage(error), error: true);
    } finally {
      if (mounted) setState(() => _savingFee = false);
    }
  }

  Future<void> _resetPassword() async {
    final email = widget.profile.userId.isEmpty
        ? ''
        : DoctorAuth().currentUser?.email ?? '';
    if (email.isEmpty) {
      showAppSnack(context, 'অ্যাকাউন্টের ইমেইল পাওয়া যায়নি', error: true);
      return;
    }
    try {
      await DoctorAuth().sendPasswordReset(email);
      if (!mounted) return;
      showAppSnack(context, 'পাসওয়ার্ড রিসেট লিংক $email এ পাঠানো হয়েছে');
    } catch (error) {
      if (!mounted) return;
      showAppSnack(context, authErrorMessage(error), error: true);
    }
  }

  Future<void> _enableNotifications() async {
    try {
      final settings = await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      await PushService.syncToken(
        userId: widget.profile.userId,
        repository: widget.repository,
      );
      if (!mounted) return;
      setState(() => _notificationSettings = settings);
      showAppSnack(
        context,
        settings.authorizationStatus == AuthorizationStatus.denied
            ? 'নোটিফিকেশন অনুমতি দেওয়া হয়নি। ফোনের সেটিংস থেকে চালু করুন।'
            : 'নোটিফিকেশন চালু হয়েছে',
        error: settings.authorizationStatus == AuthorizationStatus.denied,
      );
    } catch (error) {
      if (!mounted) return;
      showAppSnack(context, 'নোটিফিকেশন চালু করা যায়নি', error: true);
    }
  }

  Future<void> _logout() async {
    final confirmed = await confirmDialog(
      context,
      title: 'লগআউট করবেন?',
      message: 'আবার লগইন না করা পর্যন্ত নতুন বুকিংয়ের নোটিফিকেশন আসবে না।',
      confirmLabel: 'লগআউট',
      destructive: true,
    );
    if (!confirmed) return;
    await PushService.removeToken(widget.profile.userId, widget.repository);
    await DoctorAuth().signOut();
  }

  @override
  Widget build(BuildContext context) {
    final notificationsOn =
        _notificationSettings?.authorizationStatus ==
            AuthorizationStatus.authorized ||
        _notificationSettings?.authorizationStatus ==
            AuthorizationStatus.provisional;
    return Scaffold(
      appBar: AppBar(title: const Text('সেটিংস')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
        children: [
          AppCard(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => MyProfileScreen(
                  profile: widget.profile,
                  repository: widget.repository,
                ),
              ),
            ),
            child: Row(
              children: [
                InitialsAvatar(name: widget.profile.nameBn, size: 48),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.profile.nameBn,
                        style: DoctorText.subtitle.copyWith(fontSize: 14),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.profile.specialtyBn.isEmpty
                            ? 'বিশেষত্ব যোগ করুন'
                            : widget.profile.specialtyBn,
                        style: DoctorText.caption.copyWith(fontSize: 11),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: DoctorPalette.muted,
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const SectionHeading(title: 'উপস্থিতি'),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'রোগীদের কাছে আপনার অবস্থা',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: DoctorPalette.ink,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (_savingStatus)
                      const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final status in DoctorProfile.onlineStatuses)
                      ChoiceChip(
                        label: Text(
                          DoctorProfile.onlineStatusLabelBn(status),
                        ),
                        selected: _status == status,
                        onSelected: _savingStatus
                            ? null
                            : (selected) {
                                if (selected) _setStatus(status);
                              },
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const SectionHeading(title: 'কনসালটেশন'),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _SettingRow(
                  icon: Icons.payments_outlined,
                  label: 'কনসালটেশন ফি',
                  value: formatTaka(widget.profile.consultationFeeCents),
                  loading: _savingFee,
                  onTap: _editFee,
                ),
                const Divider(height: 1),
                _SettingRow(
                  icon: Icons.timelapse_outlined,
                  label: 'প্রতি সেশনের সময়',
                  value: '${bnDigits(widget.profile.consultationDurationMinutes)} মিনিট',
                ),
                const Divider(height: 1),
                _SettingRow(
                  icon: Icons.videocam_outlined,
                  label: 'কনসালটেশনের ধরন',
                  value: widget.profile.consultationMethods
                      .map((item) => item == 'online' ? 'অনলাইন' : 'সরাসরি')
                      .join(' • '),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const SectionHeading(title: 'নিরাপত্তা ও নোটিফিকেশন'),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _SettingRow(
                  icon: Icons.lock_reset_outlined,
                  label: 'পাসওয়ার্ড রিসেট',
                  value: 'ইমেইলে লিংক',
                  onTap: _resetPassword,
                ),
                const Divider(height: 1),
                _SettingRow(
                  icon: Icons.notifications_active_outlined,
                  label: 'পুশ নোটিফিকেশন',
                  value: notificationsOn ? 'চালু' : 'বন্ধ',
                  onTap: notificationsOn ? null : _enableNotifications,
                  trailing: notificationsOn
                      ? const TagPill(
                          label: 'চালু',
                          tone: PillTone.success,
                          dense: true,
                        )
                      : const TagPill(
                          label: 'চালু করুন',
                          tone: PillTone.pending,
                          dense: true,
                        ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const SectionHeading(title: 'অন্যান্য'),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _SettingRow(
                  icon: Icons.help_outline_rounded,
                  label: 'সহায়তা',
                  onTap: () => showDialog<void>(
                    context: context,
                    builder: (context) => AlertDialog(
                      title: const Text(
                        'সহায়তা',
                        style: TextStyle(fontSize: 16),
                      ),
                      content: const Text(
                        'যেকোনো সমস্যায় support@relaxmet.com এ ইমেইল করুন। '
                        'আপনার নাম, BMDC নম্বর ও সমস্যার বিবরণ লিখুন।',
                        style: TextStyle(fontSize: 12.5, height: 1.55),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text('বুঝেছি'),
                        ),
                      ],
                    ),
                  ),
                ),
                const Divider(height: 1),
                _SettingRow(
                  icon: Icons.info_outline_rounded,
                  label: 'অ্যাপ সম্পর্কে',
                  value: 'সংস্করণ ১.০.০',
                  onTap: () => showAboutDialog(
                    context: context,
                    applicationName: 'RelaxMet Doctor',
                    applicationVersion: '১.০.০',
                    applicationIcon: const Padding(
                      padding: EdgeInsets.all(8),
                      child: DoctorLogoMark(size: 44),
                    ),
                    children: const [
                      Text(
                        'RelaxMet Doctor হলো RelaxMet নেটওয়ার্কের যাচাইকৃত '
                        'ডাক্তারদের জন্য অ্যাপ — অ্যাপয়েন্টমেন্ট, কনসালটেশন, '
                        'প্রেসক্রিপশন ও আয় ব্যবস্থাপনা এক জায়গায়।',
                        style: TextStyle(fontSize: 12, height: 1.55),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          SoftButton(
            label: 'লগআউট',
            icon: Icons.logout_rounded,
            foreground: DoctorPalette.danger,
            onPressed: _logout,
          ),
          const SizedBox(height: 14),
          const Center(
            child: Text(
              'RelaxMet Doctor • com.relaxmet.doctor',
              style: TextStyle(fontSize: 9.5, color: DoctorPalette.muted),
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingRow extends StatelessWidget {
  const _SettingRow({
    required this.icon,
    required this.label,
    this.value,
    this.onTap,
    this.trailing,
    this.loading = false,
  });

  final IconData icon;
  final String label;
  final String? value;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Row(
          children: [
            Icon(icon, size: 18, color: DoctorPalette.teal),
            const SizedBox(width: 11),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: DoctorPalette.ink,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            if (loading)
              const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else if (trailing != null)
              trailing!
            else if (value != null)
              Text(
                value!,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: DoctorPalette.muted,
                ),
              ),
            if (onTap != null && trailing == null) ...[
              const SizedBox(width: 4),
              const Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: DoctorPalette.muted,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
