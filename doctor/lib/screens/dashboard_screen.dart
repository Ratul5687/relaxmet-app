import 'package:flutter/material.dart';

import '../l10n/bn_format.dart';
import '../models/appointment.dart';
import '../models/consultation.dart';
import '../models/doctor_profile.dart';
import '../services/doctor_repository.dart';
import '../theme.dart';
import '../widgets/app_widgets.dart';
import 'appointment_detail_screen.dart';
import 'availability_screen.dart';
import 'earnings_screen.dart';
import 'notifications_screen.dart';
import 'prescription_screen.dart';
import 'settings_screen.dart';

/// Home tab: greeting, today's schedule, key numbers and quick actions. Every
/// number is derived from the doctor's real Firestore records; when there is no
/// data the screen says so instead of inventing activity.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    super.key,
    required this.profile,
    required this.repository,
    required this.onOpenTab,
  });

  final DoctorProfile profile;
  final DoctorRepository repository;
  final ValueChanged<int> onOpenTab;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<DoctorAppointment>>(
      stream: repository.watchAppointments(profile.userId),
      builder: (context, snapshot) {
        final appointments = snapshot.data ?? const <DoctorAppointment>[];
        return StreamBuilder<List<InboxNotification>>(
          stream: repository.watchNotifications(profile.userId),
          builder: (context, notificationSnapshot) {
            final unread = (notificationSnapshot.data ?? const [])
                .where((item) => !item.read)
                .length;
            return RefreshIndicator(
              color: DoctorPalette.teal,
              onRefresh: () async =>
                  Future<void>.delayed(const Duration(milliseconds: 450)),
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  _buildHeader(context, appointments, unread),
                  PageBody(
                    maxWidth: 680,
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 26),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildStats(appointments),
                        if (_profileIncomplete) ...[
                          const SizedBox(height: 14),
                          _buildProfileReminder(context),
                        ],
                        const SizedBox(height: 20),
                        const SectionHeading(title: 'দ্রুত কাজ'),
                        _buildQuickActions(context),
                        const SizedBox(height: 20),
                        SectionHeading(
                          title: 'আজকের অ্যাপয়েন্টমেন্ট',
                          actionLabel: 'সব দেখুন',
                          onAction: () => onOpenTab(1),
                        ),
                        _buildToday(context, appointments),
                        if (_pendingRequests(appointments) > 0) ...[
                          const SizedBox(height: 18),
                          _buildPendingBanner(context, appointments),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  bool get _profileIncomplete =>
      profile.bioBn.trim().isEmpty ||
      profile.qualificationsBn.trim().isEmpty ||
      profile.consultationFeeCents == 0;

  List<DoctorAppointment> _today(List<DoctorAppointment> all) {
    final now = DateTime.now();
    final items = all.where((item) {
      final when = item.scheduledAt;
      if (when == null) return false;
      if (item.isCancelled) return false;
      return when.year == now.year &&
          when.month == now.month &&
          when.day == now.day;
    }).toList();
    items.sort(
      (a, b) => (a.scheduledAt ?? now).compareTo(b.scheduledAt ?? now),
    );
    return items;
  }

  int _pendingRequests(List<DoctorAppointment> all) =>
      all.where((item) => item.needsAction).length;

  Widget _buildHeader(
    BuildContext context,
    List<DoctorAppointment> appointments,
    int unread,
  ) {
    final today = _today(appointments);
    final next = today.where((item) => !item.isCompleted).toList();
    final greeting = switch (DateTime.now().hour) {
      < 12 => 'শুভ সকাল',
      < 17 => 'শুভ অপরাহ্ন',
      _ => 'শুভ সন্ধ্যা',
    };
    return GradientHeader(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: InitialsAvatar(
                  name: profile.nameBn,
                  size: 42,
                  background: DoctorPalette.mint.withValues(alpha: 0.20),
                  foreground: DoctorPalette.mintBright,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      greeting,
                      style: const TextStyle(
                        color: Color(0xFFA9C2D6),
                        fontSize: 11.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      profile.nameBn,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              _CircleAction(
                icon: Icons.notifications_none_rounded,
                badge: unread,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => NotificationsScreen(
                      profile: profile,
                      repository: repository,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _CircleAction(
                icon: Icons.settings_outlined,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => SettingsScreen(
                      profile: profile,
                      repository: repository,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.white.withValues(alpha: 0.16),
                  Colors.white.withValues(alpha: 0.07),
                ],
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.calendar_today_rounded,
                            size: 13,
                            color: DoctorPalette.mint,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'আজকের সূচি',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.85),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${bnDigits(today.length)}টি অ্যাপয়েন্টমেন্ট',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        next.isEmpty
                            ? 'আজ আর কোনো অপেক্ষমাণ রোগী নেই'
                            : 'পরের রোগী ${formatTimeBn(next.first.scheduledAt!)} • '
                                  '${next.first.patientName}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFFBCD2E2),
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                GestureDetector(
                  onTap: () => onOpenTab(1),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: DoctorPalette.mintBright,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Row(
                      children: [
                        Text(
                          'দেখুন',
                          style: TextStyle(
                            color: DoctorPalette.navy,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        SizedBox(width: 3),
                        Icon(
                          Icons.arrow_forward_rounded,
                          size: 14,
                          color: DoctorPalette.navy,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStats(List<DoctorAppointment> appointments) {
    final patients = appointments
        .where((item) => !item.isCancelled && item.patientUserId.isNotEmpty)
        .map((item) => item.patientUserId)
        .toSet()
        .length;
    final now = DateTime.now();
    final monthEarnings = appointments
        .where((item) {
          if (!item.isCompleted) return false;
          final when = item.scheduledAt ?? item.updatedAt;
          if (when == null) return false;
          return when.year == now.year && when.month == now.month;
        })
        .fold<int>(0, (sum, item) => sum + item.feeCents);
    return Row(
      children: [
        Expanded(
          child: StatTile(
            label: 'মোট রোগী',
            value: bnDigits(patients),
            icon: Icons.groups_2_outlined,
            tone: DoctorPalette.teal,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: StatTile(
            label: 'রেটিং',
            value: '—',
            icon: Icons.star_border_rounded,
            tone: DoctorPalette.gold,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: StatTile(
            label: 'এই মাসের আয়',
            value: formatTaka(monthEarnings),
            icon: Icons.account_balance_wallet_outlined,
            tone: DoctorPalette.blue,
          ),
        ),
      ],
    );
  }

  Widget _buildProfileReminder(BuildContext context) {
    return AppCard(
      onTap: () => onOpenTab(3),
      color: DoctorPalette.amberSoft,
      border: false,
      child: Row(
        children: [
          const RoundIcon(
            icon: Icons.badge_outlined,
            tone: DoctorPalette.gold,
            size: 38,
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'প্রোফাইল সম্পূর্ণ করুন',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: DoctorPalette.ink,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'যোগ্যতা, পরিচিতি ও ফি দিলে রোগীরা আপনাকে সহজে খুঁজে পান।',
                  style: TextStyle(fontSize: 11, color: DoctorPalette.muted),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.chevron_right_rounded,
            color: DoctorPalette.gold,
            size: 20,
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActions(BuildContext context) {
    final actions = <(IconData, String, VoidCallback)>[
      (
        Icons.schedule_rounded,
        'সময়সূচি',
        () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => AvailabilityScreen(
              profile: profile,
              repository: repository,
            ),
          ),
        ),
      ),
      (
        Icons.description_outlined,
        'প্রেসক্রিপশন',
        () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => PrescriptionsScreen(
              profile: profile,
              repository: repository,
            ),
          ),
        ),
      ),
      (
        Icons.payments_outlined,
        'আয়',
        () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => EarningsScreen(
              profile: profile,
              repository: repository,
            ),
          ),
        ),
      ),
      (
        Icons.videocam_outlined,
        'কনসালটেশন',
        () => onOpenTab(1),
      ),
      (
        Icons.people_outline_rounded,
        'রোগী',
        () => onOpenTab(1),
      ),
      (
        Icons.forum_outlined,
        'কমিউনিটি',
        () => onOpenTab(2),
      ),
      (
        Icons.insights_outlined,
        'পরিসংখ্যান',
        () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => EarningsScreen(
              profile: profile,
              repository: repository,
            ),
          ),
        ),
      ),
      (
        Icons.tune_rounded,
        'সেটিংস',
        () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => SettingsScreen(
              profile: profile,
              repository: repository,
            ),
          ),
        ),
      ),
    ];
    return GridView.count(
      crossAxisCount: 4,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 0.86,
      children: [
        for (final action in actions)
          _QuickAction(
            icon: action.$1,
            label: action.$2,
            onTap: action.$3,
          ),
      ],
    );
  }

  Widget _buildToday(BuildContext context, List<DoctorAppointment> all) {
    final today = _today(all);
    if (today.isEmpty) {
      return const AppCard(
        child: EmptyState(
          icon: Icons.event_available_outlined,
          title: 'আজ কোনো অ্যাপয়েন্টমেন্ট নেই',
          message: 'রোগী বুক করলে এখানে সাথে সাথে দেখা যাবে। '
              'সময়সূচি খোলা রাখলে বুকিং সহজ হয়।',
          compact: true,
        ),
      );
    }
    return Column(
      children: [
        for (final appointment in today.take(4)) ...[
          _TodayTile(appointment: appointment, repository: repository),
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  Widget _buildPendingBanner(
    BuildContext context,
    List<DoctorAppointment> appointments,
  ) {
    final count = _pendingRequests(appointments);
    return AppCard(
      color: DoctorPalette.navy,
      border: false,
      onTap: () => onOpenTab(1),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: DoctorPalette.mint.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.notifications_active_outlined,
              color: DoctorPalette.mint,
              size: 19,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              '${bnDigits(count)}টি নতুন বুকিং আপনার সময় নির্ধারণের অপেক্ষায়',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                height: 1.4,
              ),
            ),
          ),
          const Icon(
            Icons.arrow_forward_rounded,
            color: DoctorPalette.mint,
            size: 18,
          ),
        ],
      ),
    );
  }
}

class _TodayTile extends StatelessWidget {
  const _TodayTile({required this.appointment, required this.repository});

  final DoctorAppointment appointment;
  final DoctorRepository repository;

  @override
  Widget build(BuildContext context) {
    final tone = appointment.needsAction
        ? PillTone.pending
        : appointment.isCompleted
        ? PillTone.neutral
        : PillTone.success;
    return AppCard(
      padding: const EdgeInsets.all(13),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => AppointmentDetailScreen(
            appointmentId: appointment.id,
            repository: repository,
          ),
        ),
      ),
      child: Row(
        children: [
          Column(
            children: [
              Text(
                appointment.scheduledAt == null
                    ? '—'
                    : formatTimeBn(appointment.scheduledAt!).split(' ').last,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: DoctorPalette.navy,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                appointment.scheduledAt == null
                    ? ''
                    : formatTimeBn(appointment.scheduledAt!).split(' ').first,
                style: const TextStyle(
                  fontSize: 9.5,
                  color: DoctorPalette.muted,
                ),
              ),
            ],
          ),
          const SizedBox(width: 12),
          Container(
            width: 1,
            height: 34,
            color: DoctorPalette.line,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  appointment.patientName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DoctorText.subtitle.copyWith(fontSize: 13.5),
                ),
                const SizedBox(height: 2),
                Text(
                  '${appointment.methodShort} • ${formatTaka(appointment.feeCents, currency: appointment.currency)}',
                  style: DoctorText.caption.copyWith(fontSize: 11),
                ),
              ],
            ),
          ),
          TagPill(label: appointment.statusLabel, tone: tone, dense: true),
        ],
      ),
    );
  }
}

class _CircleAction extends StatelessWidget {
  const _CircleAction({required this.icon, required this.onTap, this.badge = 0});

  final IconData icon;
  final VoidCallback onTap;
  final int badge;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: Colors.white, size: 19),
          ),
          if (badge > 0)
            Positioned(
              right: -3,
              top: -3,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                constraints: const BoxConstraints(minWidth: 15),
                decoration: BoxDecoration(
                  color: const Color(0xFFE2574C),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: DoctorPalette.navy, width: 1.5),
                ),
                child: Text(
                  bnDigits(badge),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 8.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: DoctorPalette.line),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: const BoxDecoration(
                  color: DoctorPalette.mintSoft,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 17, color: DoctorPalette.teal),
              ),
              const SizedBox(height: 7),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: DoctorPalette.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
