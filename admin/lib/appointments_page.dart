// Appointment operations board for authorised admin roles. Every action here
// mirrors the transition matrix in firestore.rules and writes the audit entry
// plus the patient/doctor notifications in the same batch.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app_theme.dart';
import 'auth.dart';
import 'booking_repository.dart';

enum _Queue { review, open, closed, all }

class AppointmentsPage extends StatefulWidget {
  const AppointmentsPage({super.key});

  @override
  State<AppointmentsPage> createState() => _AppointmentsPageState();
}

class _AppointmentsPageState extends State<AppointmentsPage> {
  _Queue _queue = _Queue.review;

  @override
  Widget build(BuildContext context) {
    final repository = context.read<BookingRepository>();
    final session = context.watch<AdminSession>();
    return StreamBuilder<List<BookingRecord>>(
      stream: repository.watchAppointments(),
      builder: (context, appointmentSnapshot) {
        return StreamBuilder<List<BookingRecord>>(
          stream: repository.watchProfessionals(),
          builder: (context, professionalSnapshot) {
            if (appointmentSnapshot.hasError) {
              return _ErrorPane(
                message: 'Appointments could not be loaded: ${appointmentSnapshot.error}',
                hint: 'Firestore access may be blocked by the network or by rules.',
              );
            }
            if (!appointmentSnapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final doctors = <String, BookingRecord>{
              for (final doctor in professionalSnapshot.data ?? const <BookingRecord>[])
                doctor.id: doctor,
            };
            final all = appointmentSnapshot.data!;
            final filtered = _filter(all);
            final reviewCount = all
                .where((item) => AppointmentStatus.awaitingReview.contains(item.text('status')))
                .length;
            return ListView(
              key: const Key('appointments-page'),
              padding: const EdgeInsets.all(20),
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Appointment review',
                            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Payment is verified manually. A booking is confirmed only after approval, and the doctor is notified in the same step.',
                            style: TextStyle(color: AdminColors.muted, height: 1.4),
                          ),
                        ],
                      ),
                    ),
                    if (reviewCount > 0)
                      Chip(
                        key: const Key('appointment-review-count'),
                        backgroundColor: AdminColors.amber.withValues(alpha: 0.18),
                        label: Text(
                          '$reviewCount awaiting review',
                          style: const TextStyle(color: AdminColors.amber, fontSize: 12),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _queueChip('Needs review', _Queue.review),
                    _queueChip('Open', _Queue.open),
                    _queueChip('Closed', _Queue.closed),
                    _queueChip('All', _Queue.all),
                  ],
                ),
                const SizedBox(height: 16),
                if (filtered.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(28),
                      child: Text('No appointments in this queue.'),
                    ),
                  ),
                ...filtered.map(
                  (appointment) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _AppointmentTile(
                      appointment: appointment,
                      doctor: doctors[appointment.text('doctorId')],
                      roles: session.roles,
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  List<BookingRecord> _filter(List<BookingRecord> all) {
    return all.where((item) {
      final status = item.text('status');
      return switch (_queue) {
        _Queue.review => AppointmentStatus.awaitingReview.contains(status),
        _Queue.open => AppointmentStatus.open.contains(status) &&
            !AppointmentStatus.awaitingReview.contains(status),
        _Queue.closed => const [
            AppointmentStatus.completed,
            AppointmentStatus.cancelled,
            AppointmentStatus.rejected,
            AppointmentStatus.refunded,
          ].contains(status),
        _Queue.all => true,
      };
    }).toList();
  }

  Widget _queueChip(String label, _Queue value) {
    final selected = _queue == value;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => setState(() => _queue = value),
      selectedColor: AdminColors.cyan.withValues(alpha: 0.16),
      labelStyle: TextStyle(
        color: selected ? AdminColors.cyan : AdminColors.ink,
        fontSize: 12,
      ),
      side: const BorderSide(color: AdminColors.line),
    );
  }
}

class _AppointmentTile extends StatelessWidget {
  const _AppointmentTile({
    required this.appointment,
    required this.doctor,
    required this.roles,
  });

  final BookingRecord appointment;
  final BookingRecord? doctor;
  final Set<AdminRole> roles;

  @override
  Widget build(BuildContext context) {
    final status = appointment.text('status');
    final scheduledAt = appointment.date('scheduledAt');
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => showDialog<void>(
          context: context,
          builder: (_) => _AppointmentDialog(appointment: appointment, doctor: doctor),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _StatusPill(status: status),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      doctor?.text('nameBn').isNotEmpty == true
                          ? doctor!.text('nameBn')
                          : appointment.text('doctorId'),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Text(
                    formatAdminDateTime(scheduledAt),
                    style: const TextStyle(color: AdminColors.muted, fontSize: 12),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 16,
                runSpacing: 4,
                children: [
                  Text('Patient: ${appointment.text('patientName').isEmpty ? '—' : appointment.text('patientName')}'),
                  Text('Method: ${appointment.text('consultationMethod') == 'online' ? 'Online' : 'In person'}'),
                  Text('Fee: ${formatMoney(appointment.number('feeCents'), appointment.text('currency'))}'),
                  Text('Payment: ${appointment.text('paymentStatus')}'),
                  if (appointment.text('paymentReference').isNotEmpty)
                    Text('Ref: ${appointment.text('paymentReference')}'),
                ],
              ),
              if (appointment.text('rejectionReason').isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  'Rejected: ${appointment.text('rejectionReason')}',
                  style: const TextStyle(color: AdminColors.coral, fontSize: 12),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      AppointmentStatus.timeConfirmed || AppointmentStatus.completed => AdminColors.green,
      AppointmentStatus.cancelled || AppointmentStatus.rejected || AppointmentStatus.refunded => AdminColors.coral,
      AppointmentStatus.adminApproved || AppointmentStatus.doctorNotified => AdminColors.cyan,
      _ => AdminColors.amber,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        AppointmentStatus.labelBn(status),
        style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _AppointmentDialog extends StatefulWidget {
  const _AppointmentDialog({required this.appointment, required this.doctor});

  final BookingRecord appointment;
  final BookingRecord? doctor;

  @override
  State<_AppointmentDialog> createState() => _AppointmentDialogState();
}

class _AppointmentDialogState extends State<_AppointmentDialog> {
  bool _busy = false;
  String? _message;

  BookingRecord get appointment => widget.appointment;
  String get status => appointment.text('status');

  Future<void> _run(String label, Future<void> Function(String actorUid) action) async {
    final session = context.read<AdminSession>();
    final actorUid = session.account?.uid;
    if (actorUid == null) {
      setState(() => _message = 'Sign in again before changing a booking.');
      return;
    }
    setState(() {
      _busy = true;
      _message = '$label…';
    });
    try {
      await action(actorUid);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = '$label completed.';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = '$label failed: $error';
      });
    }
  }

  Future<void> _approve() => _run('Approve', (actorUid) {
        return context.read<BookingRepository>().adminTransition(
              appointment: appointment,
              nextStatus: AppointmentStatus.adminApproved,
              actorUid: actorUid,
            );
      });

  Future<void> _markReviewed() => _run('Move to review', (actorUid) {
        return context.read<BookingRepository>().adminTransition(
              appointment: appointment,
              nextStatus: AppointmentStatus.pendingAdminApproval,
              actorUid: actorUid,
            );
      });

  Future<void> _reject() async {
    final reason = await _askText('Rejection reason', 'Explain the decision for the audit trail.');
    if (reason == null) return;
    await _run('Reject', (actorUid) {
      return context.read<BookingRepository>().adminTransition(
            appointment: appointment,
            nextStatus: AppointmentStatus.rejected,
            actorUid: actorUid,
            rejectionReason: reason,
            releaseSlot: true,
          );
    });
  }

  Future<void> _cancel() async {
    final reason = await _askText('Cancellation note', 'Optional. The slot is released for other patients.');
    if (reason == null) return;
    await _run('Cancel', (actorUid) {
      return context.read<BookingRepository>().adminTransition(
            appointment: appointment,
            nextStatus: AppointmentStatus.cancelled,
            actorUid: actorUid,
            adminNote: reason,
            releaseSlot: true,
          );
    });
  }

  Future<void> _complete() => _run('Complete', (actorUid) {
        return context.read<BookingRepository>().adminTransition(
              appointment: appointment,
              nextStatus: AppointmentStatus.completed,
              actorUid: actorUid,
            );
      });

  Future<void> _refund() async {
    final reference = await _askText('Refund reference', 'Reference of the manual refund.');
    if (reference == null) return;
    await _run('Refund', (actorUid) {
      return context.read<BookingRepository>().adminTransition(
            appointment: appointment,
            nextStatus: AppointmentStatus.refunded,
            actorUid: actorUid,
            refundReference: reference,
          );
    });
  }

  Future<void> _reschedule() async {
    final current = appointment.date('scheduledAt') ?? DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
    );
    if (time == null) return;
    final next = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    final nextStatus = status == AppointmentStatus.timeConfirmed
        ? AppointmentStatus.timePending
        : status;
    await _run('Reschedule', (actorUid) {
      return context.read<BookingRepository>().adminTransition(
            appointment: appointment,
            nextStatus: nextStatus,
            actorUid: actorUid,
            scheduledAt: next,
            adminNote: 'Rescheduled by admin to ${formatAdminDateTime(next)}',
          );
    });
  }

  Future<String?> _askText(String title, String hint) async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          maxLines: 3,
          decoration: InputDecoration(hintText: hint),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(null), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final repository = context.read<BookingRepository>();
    final history = appointment.maps('history').reversed.toList();
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720, maxHeight: 760),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Appointment ${appointment.id}',
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _StatusPill(status: status),
                  Chip(label: Text('Slot: ${appointment.text('slotId').isEmpty ? 'none' : appointment.text('slotId')}')),
                ],
              ),
              const SizedBox(height: 14),
              _line('Doctor', widget.doctor?.text('nameBn') ?? appointment.text('doctorId')),
              _line('Doctor account UID', appointment.text('doctorUserId')),
              _line('Patient', appointment.text('patientName')),
              _line('Patient contact', appointment.text('patientContact')),
              _line('Scheduled at', formatAdminDateTime(appointment.date('scheduledAt'))),
              _line('Consultation method', appointment.text('consultationMethod') == 'online' ? 'Online' : 'In person'),
              _line('Fee', formatMoney(appointment.number('feeCents'), appointment.text('currency'))),
              _line('Payment status', appointment.text('paymentStatus')),
              _line('Payment reference', appointment.text('paymentReference')),
              _line('Patient note', appointment.text('patientNote')),
              _line('Admin note', appointment.text('adminNote')),
              if (appointment.text('rejectionReason').isNotEmpty)
                _line('Rejection reason', appointment.text('rejectionReason')),
              _line('Meeting URL', appointment.text('meetingUrl')),
              const SizedBox(height: 12),
              const Text('Notification delivery', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              StreamBuilder<List<BookingRecord>>(
                stream: repository.watchAppointmentNotifications(appointment.id),
                builder: (context, snapshot) {
                  final items = snapshot.data ?? const <BookingRecord>[];
                  if (!snapshot.hasData) return const Text('Loading notifications…');
                  if (items.isEmpty) {
                    return const Text(
                      'No in-app notification recorded for this appointment yet.',
                      style: TextStyle(color: AdminColors.muted),
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: items
                        .map((item) => Text(
                              '• ${item.text('type')} → ${item.text('userId')} · '
                              '${item.flag('read') ? 'read' : 'unread'} · in-app only',
                              style: const TextStyle(fontSize: 12, color: AdminColors.muted),
                            ))
                        .toList(),
                  );
                },
              ),
              const SizedBox(height: 14),
              const Text('History', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              if (history.isEmpty)
                const Text('No status history yet.', style: TextStyle(color: AdminColors.muted))
              else
                ...history.map(
                  (entry) => Text(
                    '• ${entry['previousStatus'] ?? '—'} → ${entry['status'] ?? '—'}'
                    ' · ${formatAdminDateTime(entry['scheduledAt'] is DateTime ? entry['scheduledAt'] as DateTime : null)}',
                    style: const TextStyle(fontSize: 12, color: AdminColors.muted),
                  ),
                ),
              const SizedBox(height: 18),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (status == AppointmentStatus.paymentReceived)
                    FilledButton(
                      key: const Key('appointment-mark-review'),
                      onPressed: _busy ? null : _markReviewed,
                      child: const Text('Move to admin review'),
                    ),
                  if (AppointmentStatus.adminTransition(status, AppointmentStatus.adminApproved) &&
                      status != AppointmentStatus.adminApproved)
                    FilledButton(
                      key: const Key('appointment-approve'),
                      onPressed: _busy ? null : _approve,
                      child: const Text('Approve booking'),
                    ),
                  if (status != AppointmentStatus.rejected &&
                      AppointmentStatus.adminTransition(status, AppointmentStatus.rejected))
                    OutlinedButton(
                      key: const Key('appointment-reject'),
                      onPressed: _busy ? null : _reject,
                      child: const Text('Reject'),
                    ),
                  if (status != AppointmentStatus.cancelled &&
                      AppointmentStatus.adminTransition(status, AppointmentStatus.cancelled))
                    OutlinedButton(
                      key: const Key('appointment-cancel'),
                      onPressed: _busy ? null : _cancel,
                      child: const Text('Cancel booking'),
                    ),
                  if (AppointmentStatus.adminTransition(status, AppointmentStatus.completed))
                    FilledButton.tonal(
                      key: const Key('appointment-complete'),
                      onPressed: _busy ? null : _complete,
                      child: const Text('Mark completed'),
                    ),
                  OutlinedButton(
                    key: const Key('appointment-reschedule'),
                    onPressed: _busy ? null : _reschedule,
                    child: const Text('Reschedule'),
                  ),
                  if (AppointmentStatus.adminTransition(status, AppointmentStatus.refunded))
                    OutlinedButton(
                      key: const Key('appointment-refund'),
                      onPressed: _busy ? null : _refund,
                      child: const Text('Record refund'),
                    ),
                ],
              ),
              if (_message != null) ...[
                const SizedBox(height: 12),
                Text(_message!, style: const TextStyle(color: AdminColors.cyan)),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _line(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        '$label: ${value.trim().isEmpty ? '—' : value}',
        style: const TextStyle(fontSize: 13, height: 1.4),
      ),
    );
  }
}

class _ErrorPane extends StatelessWidget {
  const _ErrorPane({required this.message, required this.hint});

  final String message;
  final String hint;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline, color: AdminColors.coral),
                const SizedBox(height: 8),
                Text(message, textAlign: TextAlign.center),
                const SizedBox(height: 6),
                Text(
                  hint,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AdminColors.muted, fontSize: 12),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String formatAdminDateTime(DateTime? value) {
  if (value == null) return '—';
  final local = value.toLocal();
  final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final minute = local.minute.toString().padLeft(2, '0');
  final suffix = local.hour < 12 ? 'AM' : 'PM';
  return '${local.day}/${local.month}/${local.year} $hour:$minute $suffix';
}

String formatMoney(int cents, String currency) {
  final amount = (cents / 100).toStringAsFixed(cents % 100 == 0 ? 0 : 2);
  return currency == 'BDT' ? '৳$amount' : '$currency $amount';
}
