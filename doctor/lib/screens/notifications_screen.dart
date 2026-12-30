import 'package:flutter/material.dart';

import '../l10n/bn_format.dart';
import '../models/consultation.dart';
import '../models/doctor_profile.dart';
import '../services/auth_service.dart';
import '../services/doctor_repository.dart';
import '../theme.dart';
import '../widgets/app_widgets.dart';
import 'appointment_detail_screen.dart';

/// The doctor's inbox: appointment updates, payment/approval messages and
/// system notices, all read from the `notifications` collection.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({
    super.key,
    required this.profile,
    required this.repository,
  });

  final DoctorProfile profile;
  final DoctorRepository repository;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  int _filter = 0;

  bool _matches(InboxNotification item) {
    if (_filter == 0) return true;
    final type = item.type.toLowerCase();
    if (_filter == 1) {
      return type.contains('appointment') || type.contains('booking');
    }
    return type.contains('payment') ||
        type.contains('earning') ||
        type.contains('refund');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('নোটিফিকেশন')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 8),
            child: Row(
              children: [
                _chip(0, 'সব'),
                const SizedBox(width: 8),
                _chip(1, 'অ্যাপয়েন্টমেন্ট'),
                const SizedBox(width: 8),
                _chip(2, 'পেমেন্ট'),
              ],
            ),
          ),
          Expanded(
            child: StreamBuilder<List<InboxNotification>>(
              stream: widget.repository.watchNotifications(widget.profile.userId),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return ErrorState(message: dataErrorMessage(snapshot.error!));
                }
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const LoadingState(label: 'নোটিফিকেশন লোড হচ্ছে…');
                }
                final items = (snapshot.data ?? const <InboxNotification>[])
                    .where(_matches)
                    .toList();
                if (items.isEmpty) {
                  return const SingleChildScrollView(
                    child: EmptyState(
                      icon: Icons.notifications_none_rounded,
                      title: 'কোনো নোটিফিকেশন নেই',
                      message: 'নতুন বুকিং, পেমেন্ট বা অ্যাডমিন সিদ্ধান্তের খবর '
                          'এখানে দেখা যাবে।',
                    ),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(18, 6, 18, 24),
                  itemCount: items.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: 9),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    final isAppointment = item.appointmentId.isNotEmpty;
                    return AppCard(
                      padding: const EdgeInsets.all(13),
                      color: item.read ? Colors.white : DoctorPalette.mintSoft,
                      onTap: () async {
                        try {
                          if (!item.read) {
                            await widget.repository.markNotificationRead(
                              item.id,
                            );
                          }
                        } catch (_) {
                          // Reading the inbox must not be blocked by a write.
                        }
                        if (!context.mounted) return;
                        if (isAppointment) {
                          openAppointmentById(
                            context,
                            widget.repository,
                            item.appointmentId,
                          );
                        }
                      },
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          RoundIcon(
                            icon: item.type.contains('payment')
                                ? Icons.payments_outlined
                                : item.type.contains('appointment')
                                ? Icons.event_note_outlined
                                : Icons.campaign_outlined,
                            tone: item.type.contains('payment')
                                ? DoctorPalette.green
                                : DoctorPalette.teal,
                            size: 36,
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        item.titleBn,
                                        style: DoctorText.subtitle.copyWith(
                                          fontSize: 12.5,
                                        ),
                                      ),
                                    ),
                                    if (!item.read)
                                      Container(
                                        width: 7,
                                        height: 7,
                                        decoration: const BoxDecoration(
                                          color: DoctorPalette.teal,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  item.bodyBn,
                                  style: DoctorText.caption.copyWith(
                                    fontSize: 11.5,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  item.createdAt == null
                                      ? ''
                                      : relativeBn(item.createdAt!),
                                  style: const TextStyle(
                                    fontSize: 9.5,
                                    color: DoctorPalette.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(int index, String label) {
    final selected = _filter == index;
    return GestureDetector(
      onTap: () => setState(() => _filter = index),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? DoctorPalette.navy : Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? DoctorPalette.navy : DoctorPalette.line,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : DoctorPalette.ink,
          ),
        ),
      ),
    );
  }
}
