import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/l10n.dart';
import '../../data/remote_content.dart';
import '../../data/remote_content_controller.dart';
import 'doctor_ui.dart';

/// The patient's own appointments. The list is a live Firestore stream filtered
/// by the signed-in uid, so another patient's record can never appear here.
class DoctorAppointmentsPage extends StatefulWidget {
  const DoctorAppointmentsPage({super.key, required this.doctors});

  final Map<String, RemoteProfessional> doctors;

  @override
  State<DoctorAppointmentsPage> createState() => _DoctorAppointmentsPageState();
}

class _DoctorAppointmentsPageState extends State<DoctorAppointmentsPage> {
  AppointmentGroup? _filter;
  Stream<List<RemoteAppointment>>? _stream;
  bool _booted = false;

  RemoteContentController? get _remote {
    try {
      return context.read<RemoteContentController>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_booted) return;
    _booted = true;
    _stream = _remote?.watchMyAppointments();
  }

  void _retry() {
    setState(() => _stream = _remote?.watchMyAppointments());
  }

  @override
  Widget build(BuildContext context) {
    final bengali = Localizations.localeOf(context).languageCode == 'bn';
    final stream = _stream;
    if (stream == null) {
      return _scroll(
        [
          DoctorEmptyState(
            key: const Key('doctor-appointments-empty'),
            title: context.tr(
              'অ্যাপয়েন্টমেন্ট এখন উপলব্ধ নয়',
              'Appointments are unavailable',
            ),
            body: context.tr(
              'এই বিল্ডে ব্যাকএন্ড সংযোগ নেই, তাই কোনো অ্যাপয়েন্টমেন্ট দেখানো হচ্ছে না।',
              'This build has no backend connection, so no appointment is shown.',
            ),
            icon: Icons.event_busy_outlined,
          ),
        ],
      );
    }
    return StreamBuilder<List<RemoteAppointment>>(
      stream: stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _scroll([
            DoctorEmptyState(
              key: const Key('doctor-appointments-error'),
              title: context.tr(
                'অ্যাপয়েন্টমেন্ট আনা যায়নি',
                'Appointments could not be loaded',
              ),
              body: _loadError(snapshot.error, bengali),
              icon: Icons.cloud_off_rounded,
              action: OutlinedButton(
                key: const Key('doctor-appointments-retry'),
                onPressed: _retry,
                child: Text(context.tr('আবার চেষ্টা করুন', 'Try again')),
              ),
            ),
          ]);
        }
        if (!snapshot.hasData) {
          return _scroll(const [DoctorSkeletonList(rows: 3)]);
        }
        final all = snapshot.data!;
        final filtered = _filter == null
            ? all
            : all.where((item) => item.group == _filter).toList();
        return _scroll([
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              DoctorPill(
                key: const Key('doctor-filter-all'),
                label: context.tr('সব', 'All'),
                selected: _filter == null,
                compact: true,
                onTap: () => setState(() => _filter = null),
              ),
              for (final group in AppointmentGroup.values)
                DoctorPill(
                  key: Key('doctor-filter-${group.name}'),
                  label: group.label(bengali),
                  selected: _filter == group,
                  compact: true,
                  onTap: () => setState(
                    () => _filter = _filter == group ? null : group,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          if (all.isEmpty)
            DoctorEmptyState(
              key: const Key('doctor-appointments-empty'),
              title: context.tr(
                'এখনো কোনো অ্যাপয়েন্টমেন্ট নেই',
                'No appointments yet',
              ),
              body: context.tr(
                'ডাক্তার বেছে নিয়ে অ্যাপয়েন্টমেন্টের অনুরোধ পাঠালে তা এখানে দেখা যাবে।',
                'Book a doctor and your requests will appear here.',
              ),
              icon: Icons.calendar_month_outlined,
            )
          else if (filtered.isEmpty)
            DoctorEmptyState(
              title: context.tr('এই অবস্থায় কিছু নেই', 'Nothing in this status'),
              body: context.tr(
                'অন্য অবস্থা বেছে নিয়ে দেখুন।',
                'Choose another status to see more.',
              ),
              icon: Icons.filter_alt_off_outlined,
            )
          else
            for (final appointment in filtered)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _AppointmentCard(
                  key: Key('doctor-appointment-${appointment.id}'),
                  appointment: appointment,
                  doctor: widget.doctors[appointment.doctorId],
                  bengali: bengali,
                  onOpen: () => _openDetails(appointment),
                ),
              ),
        ]);
      },
    );
  }

  Widget _scroll(List<Widget> children) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: children,
    );
  }

  String _loadError(Object? error, bool bengali) {
    if (error is AnonymousAuthDisabledException) {
      return bengali
          ? 'Firebase-এ অ্যানোনিমাস সাইন-ইন বন্ধ, তাই আপনার অ্যাপয়েন্টমেন্ট দেখা যাচ্ছে না।'
          : 'Anonymous sign-in is disabled in Firebase, so your appointments cannot be listed.';
    }
    return bengali
        ? 'সংযোগ বা অনুমতি সমস্যা। আবার চেষ্টা করুন।'
        : 'A connection or permission problem. Please try again.';
  }

  Future<void> _openDetails(RemoteAppointment appointment) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: DoctorColors.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) => _DetailsSheet(
        appointment: appointment,
        doctor: widget.doctors[appointment.doctorId],
        onPay: () {
          Navigator.of(sheetContext).pop();
          _submitReference(appointment);
        },
        onCancel: () {
          Navigator.of(sheetContext).pop();
          _cancel(appointment);
        },
        onJoin: () => _join(appointment),
      ),
    );
  }

  Future<void> _submitReference(RemoteAppointment appointment) async {
    final controller = TextEditingController();
    final title = context.trRead('পেমেন্টের তথ্য', 'Payment details');
    final body = context.trRead(
      'পেমেন্ট গেটওয়ে এখনো চালু হয়নি। ট্রানজেকশন আইডি দিলে অ্যাডমিন যাচাই করে অনুমোদন দেবেন।',
      'No payment gateway is active yet. Submit the transaction id and an admin verifies it.',
    );
    final label = context.trRead('ট্রানজেকশন আইডি', 'Transaction ID');
    final cancelLabel = context.trRead('বাতিল', 'Cancel');
    final submitLabel = context.trRead('জমা দিন', 'Submit');
    final reference = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(body, style: const TextStyle(fontSize: 11.5, height: 1.5)),
            const SizedBox(height: 12),
            TextField(
              key: const Key('doctor-payment-reference'),
              controller: controller,
              maxLength: 120,
              decoration: InputDecoration(labelText: label),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(cancelLabel),
          ),
          FilledButton(
            key: const Key('doctor-payment-submit'),
            onPressed: () =>
                Navigator.of(dialogContext).pop(controller.text.trim()),
            child: Text(submitLabel),
          ),
        ],
      ),
    );
    controller.dispose();
    if (reference == null || reference.isEmpty) return;
    final remote = _remote;
    if (remote == null) return;
    try {
      await remote.submitPaymentReference(appointment.id, reference);
      if (!mounted) return;
      _snack(
        context.trRead(
          'পেমেন্টের তথ্য জমা হয়েছে — অ্যাডমিন যাচাইয়ের অপেক্ষায়।',
          'Payment details submitted — waiting for admin verification.',
        ),
      );
    } catch (_) {
      if (!mounted) return;
      _snack(
        context.trRead(
          'জমা দেওয়া যায়নি। আবার চেষ্টা করুন।',
          'Could not submit. Please try again.',
        ),
      );
    }
  }

  Future<void> _cancel(RemoteAppointment appointment) async {
    final title = context.trRead('বাতিল করবেন?', 'Cancel this appointment?');
    final body = context.trRead(
      'বাতিল করলে এই বুকিং আর সক্রিয় থাকবে না। পেমেন্ট যাচাই হয়ে থাকলে রিফান্ড অ্যাডমিন নির্ধারণ করবেন।',
      'Cancelling ends this booking. If a payment was verified, an admin decides the refund.',
    );
    final no = context.trRead('না', 'No');
    final yes = context.trRead('হ্যাঁ, বাতিল', 'Yes, cancel');
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(body, style: const TextStyle(fontSize: 12, height: 1.5)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(no),
          ),
          FilledButton(
            key: const Key('doctor-cancel-confirm'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(yes),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final remote = _remote;
    if (remote == null) return;
    try {
      await remote.cancelAppointment(appointment.id);
      if (!mounted) return;
      _snack(context.trRead('বাতিল করা হয়েছে।', 'Cancelled.'));
    } catch (_) {
      if (!mounted) return;
      _snack(
        context.trRead(
          'বাতিল করা যায়নি। আবার চেষ্টা করুন।',
          'Could not cancel. Please try again.',
        ),
      );
    }
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _join(RemoteAppointment appointment) async {
    final url = appointment.meetingUrl?.trim();
    if (url == null || url.isEmpty) return;
    var opened = false;
    try {
      opened = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      opened = false;
    }
    if (!opened && mounted) {
      _snack(
        context.trRead('মিটিং লিংক খোলা যায়নি।', 'The meeting link could not be opened.'),
      );
    }
  }
}

class _DetailsSheet extends StatelessWidget {
  const _DetailsSheet({
    required this.appointment,
    required this.doctor,
    required this.onPay,
    required this.onCancel,
    required this.onJoin,
  });

  final RemoteAppointment appointment;
  final RemoteProfessional? doctor;
  final VoidCallback onPay;
  final VoidCallback onCancel;
  final VoidCallback onJoin;

  @override
  Widget build(BuildContext context) {
    final bengali = Localizations.localeOf(context).languageCode == 'bn';
    final doctorName = doctor?.name(bengali) ?? context.tr('ডাক্তার', 'Doctor');
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 22),
        child: Column(
          key: Key('doctor-appointment-details-${appointment.id}'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.tr(
                      'অ্যাপয়েন্টমেন্টের বিস্তারিত',
                      'Appointment details',
                    ),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: DoctorColors.ink,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 4),
            DoctorCardShell(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Row(
                    label: context.tr('বুকিং আইডি', 'Booking ID'),
                    value: appointment.id,
                  ),
                  _Row(
                    label: context.tr('ডাক্তার', 'Doctor'),
                    value: doctorName,
                  ),
                  _Row(
                    label: context.tr('তারিখ ও সময়', 'Date and time'),
                    value: appointment.scheduledAt == null
                        ? '—'
                        : '${doctorDayLabel(appointment.scheduledAt!.toLocal(), bengali)} · ${clockTime(appointment.scheduledAt!.toLocal())}',
                  ),
                  _Row(
                    label: context.tr('পদ্ধতি', 'Method'),
                    value: appointment.methodLabel(bengali),
                  ),
                  _Row(label: context.tr('ফি', 'Fee'), value: appointment.fee),
                  _Row(
                    label: context.tr('পেমেন্ট', 'Payment'),
                    value: appointment.paymentLabel(bengali),
                  ),
                  _Row(
                    label: context.tr('অবস্থা', 'Status'),
                    value: appointment.statusLabel(bengali),
                  ),
                  if (appointment.patientNote.isNotEmpty)
                    _Row(
                      label: context.tr('আপনার নোট', 'Your note'),
                      value: appointment.patientNote,
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (appointment.canSubmitPayment)
              SizedBox(
                height: 46,
                width: double.infinity,
                child: FilledButton(
                  key: Key('doctor-appointment-pay-${appointment.id}'),
                  onPressed: onPay,
                  style: FilledButton.styleFrom(
                    backgroundColor: DoctorColors.teal,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                  child: Text(
                    context.tr('পেমেন্টের তথ্য দিন', 'Submit payment details'),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            if (appointment.canJoin) ...[
              SizedBox(
                height: 46,
                width: double.infinity,
                child: FilledButton.icon(
                  key: Key('doctor-appointment-join-${appointment.id}'),
                  onPressed: onJoin,
                  icon: const Icon(Icons.videocam_rounded, size: 18),
                  label: Text(
                    context.tr(
                      'কনসালটেশন রুমে যোগ দিন',
                      'Join consultation room',
                    ),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: DoctorColors.teal,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
            DoctorNote(
              text: appointment.canJoin
                  ? context.tr(
                      'গুগল মিট লিংক ডাক্তার নিশ্চিত করেছেন। কনসালটেশন শেষ হলে এই লিংক আর কাজ করবে না।',
                      'The doctor confirmed the Google Meet link. It stops working once the consultation ends.',
                    )
                  : context.tr(
                      'ডাক্তার সময় নিশ্চিত করলে কনসালটেশন রুম ও গুগল মিট লিংক এখানে দেখা যাবে।',
                      'The consultation room and Google Meet link appear here once the doctor confirms the time.',
                    ),
              tone: appointment.canJoin
                  ? DoctorNoteTone.green
                  : DoctorNoteTone.amber,
            ),
            const SizedBox(height: 12),
            DoctorCardShell(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr('প্রেসক্রিপশন', 'Prescription'),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: DoctorColors.ink,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    context.tr(
                      'পরামর্শ শেষে ডাক্তার প্রেসক্রিপশন তৈরি করলে সেটি এখানে দেখা যাবে। এখনো কোনো প্রেসক্রিপশন নেই।',
                      'Once the doctor issues a prescription after the consultation it appears here. There is none yet.',
                    ),
                    style: const TextStyle(
                      fontSize: 11.5,
                      height: 1.5,
                      color: DoctorColors.muted,
                    ),
                  ),
                ],
              ),
            ),
            if (appointment.canCancel) ...[
              const SizedBox(height: 12),
              SizedBox(
                height: 44,
                width: double.infinity,
                child: OutlinedButton(
                  key: Key('doctor-appointment-cancel-${appointment.id}'),
                  onPressed: onCancel,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: DoctorColors.danger,
                    side: const BorderSide(color: DoctorColors.line),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                  child: Text(
                    context.tr('বাতিলের অনুরোধ', 'Request cancellation'),
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AppointmentCard extends StatelessWidget {
  const _AppointmentCard({
    super.key,
    required this.appointment,
    required this.doctor,
    required this.bengali,
    required this.onOpen,
  });

  final RemoteAppointment appointment;
  final RemoteProfessional? doctor;
  final bool bengali;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final name = doctor?.name(bengali) ?? context.tr('ডাক্তার', 'Doctor');
    return Material(
      color: DoctorColors.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: DoctorColors.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  DoctorPhoto(
                    photoUrl: doctor?.photoUrl,
                    name: name,
                    size: 46,
                    radius: 14,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: DoctorColors.ink,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          appointment.scheduledAt == null
                              ? '—'
                              : '${doctorDayLabel(appointment.scheduledAt!.toLocal(), bengali)} · ${clockTime(appointment.scheduledAt!.toLocal())}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: DoctorColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  AppointmentStatusChip(
                    status: appointment.status,
                    bengali: bengali,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '#${appointment.id}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10,
                        color: DoctorColors.muted,
                      ),
                    ),
                  ),
                  Text(
                    '${appointment.paymentLabel(bengali)} · ${appointment.fee}',
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: DoctorColors.ink,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 11.5, color: DoctorColors.muted),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: DoctorColors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
