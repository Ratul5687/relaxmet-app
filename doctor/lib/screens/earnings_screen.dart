import 'package:flutter/material.dart';

import '../l10n/bn_format.dart';
import '../models/appointment.dart';
import '../models/doctor_profile.dart';
import '../services/auth_service.dart';
import '../services/doctor_repository.dart';
import '../theme.dart';
import '../widgets/app_widgets.dart';
import 'appointment_detail_screen.dart';

/// Earnings derived only from completed consultations. Nothing is estimated:
/// if the doctor has not completed a consultation, the screen says so.
class EarningsScreen extends StatelessWidget {
  const EarningsScreen({
    super.key,
    required this.profile,
    required this.repository,
  });

  final DoctorProfile profile;
  final DoctorRepository repository;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: StreamBuilder<List<DoctorAppointment>>(
        stream: repository.watchAppointments(profile.userId),
        builder: (context, snapshot) {
          final completed = (snapshot.data ?? const <DoctorAppointment>[])
              .where((item) => item.isCompleted)
              .toList();
          final now = DateTime.now();
          final total = completed.fold<int>(
            0,
            (sum, item) => sum + item.feeCents,
          );
          final month = completed.where((item) {
            final when = item.scheduledAt ?? item.updatedAt;
            return when != null &&
                when.year == now.year &&
                when.month == now.month;
          }).fold<int>(0, (sum, item) => sum + item.feeCents);
          final pendingPayout = (snapshot.data ?? const <DoctorAppointment>[])
              .where((item) => item.isConfirmed)
              .fold<int>(0, (sum, item) => sum + item.feeCents);
          return ListView(
            padding: EdgeInsets.zero,
            children: [
              GradientHeader(
                padding: const EdgeInsets.fromLTRB(12, 10, 20, 26),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(
                            Icons.arrow_back_ios_new_rounded,
                            size: 18,
                            color: Colors.white,
                          ),
                        ),
                        const Expanded(
                          child: Text(
                            'আয়',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        TagPill(
                          label: 'BDT',
                          tone: PillTone.info,
                          dense: true,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    const Padding(
                      padding: EdgeInsets.only(left: 8),
                      child: Text(
                        'সর্বমোট আয়',
                        style: TextStyle(
                          color: Color(0xFFBCD2E2),
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: Text(
                        formatTaka(total),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.6,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: _HeaderStat(
                              label: 'এই মাসে',
                              value: formatTaka(month),
                            ),
                          ),
                          Container(
                            width: 1,
                            height: 30,
                            color: Colors.white.withValues(alpha: 0.15),
                          ),
                          Expanded(
                            child: _HeaderStat(
                              label: 'পরিশোধের অপেক্ষায়',
                              value: formatTaka(pendingPayout),
                              align: CrossAxisAlignment.end,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              PageBody(
                maxWidth: 640,
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SectionHeading(title: 'গত ৬ মাস'),
                    AppCard(
                      child: _MonthlyChart(completed: completed),
                    ),
                    const SizedBox(height: 18),
                    SectionHeading(
                      title: 'লেনদেন',
                      actionLabel: completed.isEmpty ? null : 'সব দেখুন',
                      onAction: () => Navigator.of(context).pop(),
                    ),
                    if (snapshot.connectionState == ConnectionState.waiting &&
                        !snapshot.hasData)
                      const LoadingState()
                    else if (completed.isEmpty)
                      const AppCard(
                        child: EmptyState(
                          icon: Icons.receipt_long_outlined,
                          title: 'এখনো কোনো আয় নেই',
                          message: 'কনসালটেশন সম্পন্ন করলে সেটি এখানে লেনদেন হিসেবে '
                              'যুক্ত হবে।',
                          compact: true,
                        ),
                      )
                    else
                      for (final item in completed.take(12)) ...[
                        _TransactionTile(
                          appointment: item,
                          repository: repository,
                        ),
                        const SizedBox(height: 9),
                      ],
                    const SizedBox(height: 16),
                    SoftButton(
                      label: 'উত্তোলনের অনুরোধ',
                      icon: Icons.account_balance_outlined,
                      onPressed: () => _payoutDialog(context, total),
                    ),
                    const SizedBox(height: 10),
                    const Center(
                      child: Text(
                        'RelaxMet কোনো স্বয়ংক্রিয় পেআউট করে না। প্রতিটি উত্তোলন '
                        'অ্যাকাউন্টস টিম যাচাই করে ব্যাংক/বিকাশে পাঠায়।',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 10,
                          color: DoctorPalette.muted,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _payoutDialog(BuildContext context, int total) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(
          'উত্তোলনের অনুরোধ',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'বর্তমান মোট: ${formatTaka(total)}',
              style: DoctorText.subtitle.copyWith(fontSize: 13),
            ),
            const SizedBox(height: 8),
            const Text(
              'অ্যাকাউন্টস টিমকে ইমেইলে আপনার নাম, BMDC নম্বর ও উত্তোলনের পরিমাণ '
              'লিখে পাঠান। যাচাইয়ের পর ৩ কর্মদিবসের মধ্যে ব্যাংক বা বিকাশে '
              'পাঠানো হয়।',
              style: TextStyle(fontSize: 12, height: 1.55),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('বন্ধ করুন'),
          ),
        ],
      ),
    );
  }
}

class _HeaderStat extends StatelessWidget {
  const _HeaderStat({
    required this.label,
    required this.value,
    this.align = CrossAxisAlignment.start,
  });

  final String label;
  final String value;
  final CrossAxisAlignment align;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Column(
        crossAxisAlignment: align,
        children: [
          Text(
            label,
            style: const TextStyle(color: Color(0xFFBCD2E2), fontSize: 10.5),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _MonthlyChart extends StatelessWidget {
  const _MonthlyChart({required this.completed});

  final List<DoctorAppointment> completed;

  static const _labels = [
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

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final months = List.generate(6, (index) {
      final date = DateTime(now.year, now.month - 5 + index, 1);
      return date;
    });
    final values = months.map((month) {
      return completed.where((item) {
        final when = item.scheduledAt ?? item.updatedAt;
        return when != null &&
            when.year == month.year &&
            when.month == month.month;
      }).fold<int>(0, (sum, item) => sum + item.feeCents);
    }).toList();
    final maxValue = values.fold<int>(0, (max, value) => value > max ? value : max);
    return SizedBox(
      height: 150,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var index = 0; index < months.length; index += 1)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      values[index] == 0 ? '' : formatTaka(values[index]),
                      style: const TextStyle(
                        fontSize: 8.5,
                        color: DoctorPalette.muted,
                      ),
                    ),
                    const SizedBox(height: 4),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 400),
                      height: maxValue == 0
                          ? 6
                          : (values[index] / maxValue) * 92 + 6,
                      decoration: BoxDecoration(
                        gradient: values[index] == 0
                            ? null
                            : DoctorPalette.mintGradient,
                        color: values[index] == 0
                            ? const Color(0xFFEDF1EF)
                            : null,
                        borderRadius: BorderRadius.circular(7),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _labels[months[index].month - 1],
                      style: const TextStyle(
                        fontSize: 9,
                        color: DoctorPalette.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TransactionTile extends StatelessWidget {
  const _TransactionTile({
    required this.appointment,
    required this.repository,
  });

  final DoctorAppointment appointment;
  final DoctorRepository repository;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(13),
      onTap: () => openAppointmentById(context, repository, appointment.id),
      child: Row(
        children: [
          const RoundIcon(
            icon: Icons.arrow_downward_rounded,
            tone: DoctorPalette.green,
            size: 34,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  appointment.patientName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DoctorText.subtitle.copyWith(fontSize: 12.5),
                ),
                const SizedBox(height: 2),
                Text(
                  appointment.scheduledAt == null
                      ? 'সম্পন্ন'
                      : formatDateBn(appointment.scheduledAt!),
                  style: DoctorText.caption.copyWith(fontSize: 10.5),
                ),
              ],
            ),
          ),
          Text(
            '+${formatTaka(appointment.feeCents, currency: appointment.currency)}',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: DoctorPalette.green,
            ),
          ),
        ],
      ),
    );
  }
}
