// Doctor portal. Shown inside the same Flutter web deployment as the admin
// console, but only for a signed-in user who owns a professionals document and
// holds no admin role. Every query is scoped to this doctor's own UID, and the
// Firestore rules reject anything wider.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app_theme.dart';
import 'appointments_page.dart' show formatAdminDateTime, formatMoney;
import 'auth.dart';
import 'booking_repository.dart';
import 'brand.dart';

class DoctorPortalScreen extends StatefulWidget {
  const DoctorPortalScreen({super.key});

  @override
  State<DoctorPortalScreen> createState() => _DoctorPortalScreenState();
}

class _DoctorPortalScreenState extends State<DoctorPortalScreen> {
  String _tab = 'appointments';

  @override
  Widget build(BuildContext context) {
    final session = context.watch<AdminSession>();
    final uid = session.account?.uid;
    if (uid == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final repository = context.read<BookingRepository>();
    return StreamBuilder<BookingRecord?>(
      stream: repository.watchProfessional(uid),
      builder: (context, profileSnapshot) {
        final profile = profileSnapshot.data;
        return Scaffold(
          key: const Key('doctor-portal'),
          appBar: AppBar(
            leading: const Padding(
              padding: EdgeInsets.all(8),
              child: RelaxMetMark(size: 36),
            ),
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profile?.text('nameBn').isNotEmpty == true
                      ? profile!.text('nameBn')
                      : 'Doctor portal',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const Text(
                  'RelaxMet · ডাক্তার পোর্টাল · শুধু আপনার তথ্য',
                  style: TextStyle(fontSize: 10, color: AdminColors.muted),
                ),
              ],
            ),
            actions: [
              IconButton(
                key: const Key('doctor-logout'),
                tooltip: 'Sign out',
                onPressed: session.signOut,
                icon: const Icon(Icons.logout_rounded),
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AdminColors.midnight, AdminColors.navy],
              ),
            ),
            child: Column(
              children: [
                _profileBanner(profile),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                  child: Row(
                    children: [
                      _tabChip('Appointments', 'appointments'),
                      const SizedBox(width: 8),
                      _tabChip('Availability', 'availability'),
                      const SizedBox(width: 8),
                      _tabChip('Notifications', 'notifications'),
                      const Spacer(),
                      StreamBuilder<List<BookingRecord>>(
                        stream: repository.watchNotifications(uid),
                        builder: (context, snapshot) {
                          final unread = (snapshot.data ?? const [])
                              .where((item) => !item.flag('read'))
                              .length;
                          if (unread == 0) return const SizedBox.shrink();
                          return Chip(
                            backgroundColor: AdminColors.amber.withValues(alpha: 0.16),
                            label: Text(
                              '$unread unread',
                              style: const TextStyle(color: AdminColors.amber, fontSize: 11),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: switch (_tab) {
                    'availability' => _AvailabilityTab(doctorId: profile?.id ?? uid),
                    'notifications' => _NotificationsTab(userId: uid),
                    _ => _AppointmentsTab(doctorUserId: uid),
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _profileBanner(BookingRecord? profile) {
    if (profile == null) {
      return const Padding(
        padding: EdgeInsets.fromLTRB(20, 16, 20, 0),
        child: Text('Loading your profile…', style: TextStyle(color: AdminColors.muted)),
      );
    }
    final status = profile.text('verificationStatus');
    final verified = status == 'verified' && profile.flag('verified');
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 10,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    profile.text('specialtyBn'),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  Chip(
                    label: Text(
                      verified ? 'যাচাইকৃত / verified' : '$status · awaiting verification',
                      style: TextStyle(
                        color: verified ? AdminColors.green : AdminColors.amber,
                        fontSize: 11,
                      ),
                    ),
                  ),
                  Chip(
                    label: Text(
                      formatMoney(
                        profile.number('consultationFeeCents'),
                        profile.text('currency'),
                      ),
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                verified
                    ? 'Your profile is public. Bookings appear here after an admin approves the payment.'
                    : 'Your profile is not public yet. An admin must verify it before patients can book.',
                style: const TextStyle(color: AdminColors.muted, fontSize: 12, height: 1.4),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tabChip(String label, String value) {
    final selected = _tab == value;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => setState(() => _tab = value),
      selectedColor: AdminColors.cyan.withValues(alpha: 0.16),
      labelStyle: TextStyle(
        color: selected ? AdminColors.cyan : AdminColors.ink,
        fontSize: 12,
      ),
      side: const BorderSide(color: AdminColors.line),
    );
  }
}

class _AppointmentsTab extends StatelessWidget {
  const _AppointmentsTab({required this.doctorUserId});

  final String doctorUserId;

  @override
  Widget build(BuildContext context) {
    final repository = context.read<BookingRepository>();
    return StreamBuilder<List<BookingRecord>>(
      stream: repository.watchAppointments(doctorUserId: doctorUserId),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text('Appointments could not be loaded: ${snapshot.error}'),
            ),
          );
        }
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final items = snapshot.data!;
        if (items.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'No appointment yet. An approved booking appears here automatically.',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
          children: items
              .map((item) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _DoctorAppointmentCard(appointment: item),
                  ))
              .toList(),
        );
      },
    );
  }
}

class _DoctorAppointmentCard extends StatelessWidget {
  const _DoctorAppointmentCard({required this.appointment});

  final BookingRecord appointment;

  @override
  Widget build(BuildContext context) {
    final status = appointment.text('status');
    final canSetTime = const [
      AppointmentStatus.adminApproved,
      AppointmentStatus.doctorNotified,
      AppointmentStatus.timePending,
      AppointmentStatus.timeConfirmed,
    ].contains(status);
    return Card(
      key: Key('doctor-appointment-${appointment.id}'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  appointment.text('patientName').isEmpty
                      ? 'Patient'
                      : appointment.text('patientName'),
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                ),
                Chip(
                  label: Text(
                    AppointmentStatus.labelBn(status),
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
                Text(
                  formatAdminDateTime(appointment.date('scheduledAt')),
                  style: const TextStyle(color: AdminColors.muted, fontSize: 12),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Contact: ${appointment.text('patientContact').isEmpty ? '—' : appointment.text('patientContact')}'
              ' · ${appointment.text('consultationMethod') == 'online' ? 'Online' : 'In person'}'
              ' · ${formatMoney(appointment.number('feeCents'), appointment.text('currency'))}',
              style: const TextStyle(fontSize: 12, height: 1.5),
            ),
            if (appointment.text('patientNote').isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                'Note: ${appointment.text('patientNote')}',
                style: const TextStyle(fontSize: 12, color: AdminColors.muted),
              ),
            ],
            if (appointment.flag('timeConfirmedAt') || status == AppointmentStatus.timeConfirmed) ...[
              const SizedBox(height: 4),
              const Text(
                'The patient was notified with the confirmed time.',
                style: TextStyle(color: AdminColors.green, fontSize: 12),
              ),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (canSetTime)
                  FilledButton(
                    key: Key('doctor-confirm-${appointment.id}'),
                    onPressed: () => _setTime(context, confirm: true),
                    child: const Text('Confirm consultation time'),
                  ),
                if (canSetTime && status == AppointmentStatus.timeConfirmed)
                  OutlinedButton(
                    key: Key('doctor-reschedule-${appointment.id}'),
                    onPressed: () => _setTime(context, confirm: false),
                    child: const Text('Change time'),
                  ),
                if (status == AppointmentStatus.timeConfirmed)
                  OutlinedButton(
                    key: Key('doctor-cancel-${appointment.id}'),
                    onPressed: () => _cancel(context),
                    child: const Text('Cancel appointment'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _setTime(BuildContext context, {required bool confirm}) async {
    final repository = context.read<BookingRepository>();
    final actorUid = context.read<AdminSession>().account?.uid;
    if (actorUid == null) return;
    final current = appointment.date('scheduledAt') ?? DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (date == null || !context.mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
    );
    if (time == null) return;
    if (!context.mounted) return;
    final next = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await repository.doctorSetTime(
        appointment: appointment,
        actorUid: actorUid,
        scheduledAt: next,
        confirm: confirm,
      );
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            confirm
                ? 'Time confirmed. The patient was notified in the app.'
                : 'New time proposed. The patient was notified to confirm.',
          ),
        ),
      );
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text('Could not save the time: $error')));
    }
  }

  Future<void> _cancel(BuildContext context) async {
    final repository = context.read<BookingRepository>();
    final actorUid = context.read<AdminSession>().account?.uid;
    if (actorUid == null) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await repository.doctorCancel(
        appointment: appointment,
        actorUid: actorUid,
        reason: 'Cancelled from the doctor portal',
      );
      messenger.showSnackBar(const SnackBar(content: Text('Appointment cancelled; the patient was notified.')));
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text('Could not cancel: $error')));
    }
  }
}

class _AvailabilityTab extends StatelessWidget {
  const _AvailabilityTab({required this.doctorId});

  final String doctorId;

  @override
  Widget build(BuildContext context) {
    final repository = context.read<BookingRepository>();
    return StreamBuilder<List<BookingRecord>>(
      stream: repository.watchSlots(doctorId: doctorId),
      builder: (context, snapshot) {
        final slots = snapshot.data ?? const <BookingRecord>[];
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Publish the consultation times patients can request. A booked slot cannot be hidden or deleted.',
                      style: TextStyle(color: AdminColors.muted, fontSize: 12, height: 1.4),
                    ),
                  ),
                  FilledButton.icon(
                    key: const Key('doctor-add-slot'),
                    onPressed: () => _addSlot(context, repository),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Add time'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: !snapshot.hasData
                  ? const Center(child: CircularProgressIndicator())
                  : slots.isEmpty
                      ? const Center(child: Text('No published time yet.'))
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                          itemCount: slots.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final slot = slots[index];
                            final booked = slot.text('bookedAppointmentId').isNotEmpty;
                            return Card(
                              key: Key('doctor-slot-${slot.id}'),
                              child: ListTile(
                                title: Text(formatAdminDateTime(slot.date('startAt'))),
                                subtitle: Text(
                                  booked
                                      ? 'Reserved for an appointment'
                                      : (slot.flag('active') ? 'Open for booking' : 'Hidden'),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: booked ? AdminColors.amber : AdminColors.muted,
                                  ),
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Switch(
                                      value: slot.flag('active'),
                                      onChanged: booked
                                          ? null
                                          : (value) => repository
                                              .setSlotActive(slot.id, value)
                                              .catchError((Object error) {
                                        if (context.mounted) {
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(content: Text('Update failed: $error')),
                                          );
                                        }
                                      }),
                                    ),
                                    IconButton(
                                      onPressed: booked
                                          ? null
                                          : () => repository.deleteSlot(slot.id).catchError((Object error) {
                                                if (context.mounted) {
                                                  ScaffoldMessenger.of(context).showSnackBar(
                                                    SnackBar(content: Text('Delete failed: $error')),
                                                  );
                                                }
                                              }),
                                      icon: const Icon(Icons.delete_outline),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _addSlot(BuildContext context, BookingRepository repository) async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: now.add(const Duration(days: 1)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (date == null || !context.mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 17, minute: 0),
    );
    if (time == null) return;
    if (!context.mounted) return;
    final start = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await repository.createSlot(
        doctorId: doctorId,
        startAt: start,
        endAt: start.add(const Duration(minutes: 30)),
      );
      messenger.showSnackBar(const SnackBar(content: Text('Availability published.')));
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text('Could not publish the slot: $error')));
    }
  }
}

class _NotificationsTab extends StatelessWidget {
  const _NotificationsTab({required this.userId});

  final String userId;

  @override
  Widget build(BuildContext context) {
    final repository = context.read<BookingRepository>();
    return StreamBuilder<List<BookingRecord>>(
      stream: repository.watchNotifications(userId),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final items = snapshot.data!;
        if (items.isEmpty) {
          return const Center(child: Text('No notification yet.'));
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            const Padding(
              padding: EdgeInsets.only(bottom: 10),
              child: Text(
                'In-app notifications only. This build has no background push delivery, so a message appears when the portal is open.',
                style: TextStyle(color: AdminColors.muted, fontSize: 12, height: 1.4),
              ),
            ),
            ...items.map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  key: Key('notification-${item.id}'),
                  child: ListTile(
                    leading: Icon(
                      item.flag('read') ? Icons.mark_email_read_outlined : Icons.mark_email_unread_outlined,
                      color: item.flag('read') ? AdminColors.muted : AdminColors.cyan,
                    ),
                    title: Text(item.text('titleBn')),
                    subtitle: Text(
                      item.text('bodyBn'),
                      style: const TextStyle(fontSize: 12, height: 1.5),
                    ),
                    trailing: item.flag('read')
                        ? null
                        : TextButton(
                            key: Key('notification-read-${item.id}'),
                            onPressed: () => repository.markNotificationRead(item.id).catchError((_) {}),
                            child: const Text('Read'),
                          ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
