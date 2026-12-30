import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/bn_format.dart';
import '../models/appointment.dart';
import '../services/auth_service.dart';
import '../services/doctor_repository.dart';
import '../theme.dart';
import '../widgets/app_widgets.dart';
import '../widgets/doctor_logo.dart';
import 'chat_screens.dart';
import 'consultation_screen.dart';
import 'patient_screen.dart';
import 'prescription_screen.dart';

/// Opens the live detail screen for [appointmentId]; used by notification taps
/// and by every list that shows an appointment.
void openAppointmentById(
  BuildContext context,
  DoctorRepository repository,
  String appointmentId,
) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => AppointmentDetailScreen(
        appointmentId: appointmentId,
        repository: repository,
      ),
    ),
  );
}

/// Full appointment view with the actions the doctor is allowed to take.
class AppointmentDetailScreen extends StatelessWidget {
  const AppointmentDetailScreen({
    super.key,
    required this.appointmentId,
    required this.repository,
  });

  final String appointmentId;
  final DoctorRepository repository;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DoctorAppointment?>(
      stream: repository.watchAppointment(appointmentId),
      builder: (context, snapshot) {
        final appointment = snapshot.data;
        if (snapshot.hasError) {
          return Scaffold(
            appBar: AppBar(),
            body: ErrorState(message: dataErrorMessage(snapshot.error!)),
          );
        }
        if (appointment == null &&
            snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: LoadingState(label: 'অ্যাপয়েন্টমেন্ট লোড হচ্ছে…'));
        }
        if (appointment == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const EmptyState(
              icon: Icons.search_off_rounded,
              title: 'অ্যাপয়েন্টমেন্ট পাওয়া যায়নি',
              message: 'এই বুকিংটি মুছে ফেলা হয়েছে অথবা আপনার সাথে যুক্ত নয়।',
            ),
          );
        }
        return _DetailBody(appointment: appointment, repository: repository);
      },
    );
  }
}

class _DetailBody extends StatelessWidget {
  const _DetailBody({required this.appointment, required this.repository});

  final DoctorAppointment appointment;
  final DoctorRepository repository;

  Color get _statusColor {
    if (appointment.isCompleted) return DoctorPalette.muted;
    if (appointment.isCancelled) return DoctorPalette.danger;
    if (appointment.needsAction) return DoctorPalette.gold;
    return DoctorPalette.green;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          GradientHeader(
            padding: const EdgeInsets.fromLTRB(12, 10, 20, 22),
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
                        'অ্যাপয়েন্টমেন্ট',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const DoctorLogoMark(size: 22),
                  ],
                ),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Row(
                    children: [
                      InitialsAvatar(
                        name: appointment.patientName,
                        size: 54,
                        background: Colors.white.withValues(alpha: 0.14),
                        foreground: DoctorPalette.mintBright,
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
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              appointment.patientContact.isEmpty
                                  ? 'যোগাযোগের তথ্য নেই'
                                  : appointment.patientContact,
                              style: const TextStyle(
                                color: Color(0xFFBCD2E2),
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: _statusColor.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: _statusColor.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Text(
                          appointment.statusLabel,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          PageBody(
            maxWidth: 620,
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppCard(
                  child: Column(
                    children: [
                      InfoRow(
                        icon: Icons.event_outlined,
                        label: 'তারিখ',
                        value: appointment.scheduledAt == null
                            ? 'সময় নির্ধারিত হয়নি'
                            : '${formatDateBn(appointment.scheduledAt!)} '
                                  '(${weekdayBn(appointment.scheduledAt!)})',
                      ),
                      const Divider(),
                      InfoRow(
                        icon: Icons.schedule_rounded,
                        label: 'সময়',
                        value: appointment.scheduledAt == null
                            ? '—'
                            : formatTimeBn(appointment.scheduledAt!),
                      ),
                      const Divider(),
                      InfoRow(
                        icon: appointment.isOnline
                            ? Icons.videocam_outlined
                            : Icons.local_hospital_outlined,
                        label: 'কনসালটেশনের ধরন',
                        value: appointment.methodLabel,
                      ),
                      const Divider(),
                      InfoRow(
                        icon: Icons.payments_outlined,
                        label: 'কনসালটেশন ফি',
                        value: formatTaka(
                          appointment.feeCents,
                          currency: appointment.currency,
                        ),
                      ),
                      const Divider(),
                      InfoRow(
                        icon: Icons.receipt_long_outlined,
                        label: 'বুকিং রেফারেন্স',
                        value: appointment.id,
                        trailing: IconButton(
                          onPressed: () {
                            Clipboard.setData(
                              ClipboardData(text: appointment.id),
                            );
                            showAppSnack(context, 'রেফারেন্স কপি হয়েছে');
                          },
                          icon: const Icon(
                            Icons.copy_rounded,
                            size: 16,
                            color: DoctorPalette.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (appointment.patientNote.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  const SectionHeading(title: 'রোগীর নোট'),
                  AppCard(
                    color: const Color(0xFFFFFBEE),
                    border: false,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.format_quote_rounded,
                          size: 18,
                          color: DoctorPalette.gold,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            appointment.patientNote,
                            style: DoctorText.body.copyWith(fontSize: 12.5),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (appointment.canJoinVideo) ...[
                  const SizedBox(height: 14),
                  SectionHeading(
                    title: 'ভিডিও কনসালটেশন',
                    actionLabel: 'লিংক কপি',
                    onAction: () {
                      Clipboard.setData(
                        ClipboardData(text: appointment.meetingUrl!),
                      );
                      showAppSnack(context, 'মিটিং লিংক কপি হয়েছে');
                    },
                  ),
                  AppCard(
                    color: DoctorPalette.navy,
                    border: false,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const RoundIcon(
                              icon: Icons.videocam_rounded,
                              tone: DoctorPalette.mintBright,
                              size: 38,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Google Meet',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    appointment.meetingUrl!,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Color(0xFFBCD2E2),
                                      fontSize: 10.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        SoftButton(
                          label: 'কনসালটেশন রুমে যান',
                          icon: Icons.arrow_outward_rounded,
                          height: 44,
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => ConsultationRoomScreen(
                                appointment: appointment,
                                repository: repository,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                _Actions(appointment: appointment, repository: repository),
                const SizedBox(height: 18),
                Center(
                  child: Text(
                    'সর্বশেষ হালনাগাদ: '
                    '${appointment.updatedAt == null ? '—' : relativeBn(appointment.updatedAt!)}',
                    style: const TextStyle(
                      fontSize: 10.5,
                      color: DoctorPalette.muted,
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
}

class _Actions extends StatelessWidget {
  const _Actions({required this.appointment, required this.repository});

  final DoctorAppointment appointment;
  final DoctorRepository repository;

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];

    if (appointment.needsAction) {
      children.add(
        PrimaryButton(
          label: 'সময় নিশ্চিত করুন',
          icon: Icons.event_available_rounded,
          onPressed: () => acceptAppointmentFlow(
            context,
            appointment: appointment,
            repository: repository,
          ),
        ),
      );
      children.add(const SizedBox(height: 10));
      children.add(
        SoftButton(
          label: 'আবেদন বাতিল করুন',
          icon: Icons.close_rounded,
          foreground: DoctorPalette.danger,
          onPressed: () => rejectAppointmentFlow(
            context,
            appointment: appointment,
            repository: repository,
          ),
        ),
      );
    }

    if (appointment.isConfirmed) {
      children.add(
        PrimaryButton(
          label: 'কনসালটেশন শুরু করুন',
          icon: Icons.videocam_rounded,
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => ConsultationRoomScreen(
                appointment: appointment,
                repository: repository,
              ),
            ),
          ),
        ),
      );
      children.add(const SizedBox(height: 10));
      children.add(
        Row(
          children: [
            Expanded(
              child: SoftButton(
                label: 'প্রেসক্রিপশন',
                icon: Icons.description_outlined,
                height: 46,
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => PrescriptionEditorScreen(
                      appointment: appointment,
                      repository: repository,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: SoftButton(
                label: 'সম্পন্ন করুন',
                icon: Icons.task_alt_rounded,
                height: 46,
                foreground: DoctorPalette.green,
                onPressed: () async {
                  final confirmed = await confirmDialog(
                    context,
                    title: 'কনসালটেশন সম্পন্ন?',
                    message:
                        'নিশ্চিত করলে এই অ্যাপয়েন্টমেন্ট সম্পন্ন হিসেবে গণ্য হবে এবং '
                        'আয়ের হিসাবে যুক্ত হবে।',
                    confirmLabel: 'সম্পন্ন করুন',
                  );
                  if (!confirmed) return;
                  try {
                    await repository.completeAppointment(
                      appointment: appointment,
                      doctorUserId: appointment.doctorUserId,
                    );
                    if (!context.mounted) return;
                    showAppSnack(context, 'কনসালটেশন সম্পন্ন হয়েছে');
                  } catch (error) {
                    if (!context.mounted) return;
                    showAppSnack(
                      context,
                      dataErrorMessage(error),
                      error: true,
                    );
                  }
                },
              ),
            ),
          ],
        ),
      );
      children.add(const SizedBox(height: 10));
      children.add(
        SoftButton(
          label: 'সেশন বাতিল করুন',
          icon: Icons.event_busy_outlined,
          foreground: DoctorPalette.danger,
          onPressed: () => rejectAppointmentFlow(
            context,
            appointment: appointment,
            repository: repository,
          ),
        ),
      );
    }

    if (appointment.canChat) {
      children.add(const SizedBox(height: 10));
      children.add(
        SoftButton(
          label: 'রোগীর সাথে চ্যাট করুন',
          icon: Icons.forum_outlined,
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => ChatThreadScreen(
                appointmentId: appointment.id,
                patientUserId: appointment.patientUserId,
                patientName: appointment.patientName,
                doctorUserId: appointment.doctorUserId,
                repository: repository,
                appointment: appointment,
              ),
            ),
          ),
        ),
      );
    }

    children.add(const SizedBox(height: 10));
    children.add(
      SoftButton(
        label: 'রোগীর প্রোফাইল',
        icon: Icons.person_outline_rounded,
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => PatientProfileScreen(
              appointment: appointment,
              repository: repository,
            ),
          ),
        ),
      ),
    );

    if (children.isEmpty) {
      return const AppCard(
        child: EmptyState(
          icon: Icons.check_circle_outline,
          title: 'কোনো কাজ বাকি নেই',
          message: 'এই অ্যাপয়েন্টমেন্টের জন্য এখন কোনো ব্যবস্থা নেওয়ার প্রয়োজন নেই।',
          compact: true,
        ),
      );
    }
    return Column(children: children);
  }
}

/// Accept flow: pick the confirmed date/time (and an optional meeting link).
Future<void> acceptAppointmentFlow(
  BuildContext context, {
  required DoctorAppointment appointment,
  required DoctorRepository repository,
}) async {
  final result = await showModalBottomSheet<_AcceptResult>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _AcceptSheet(appointment: appointment),
  );
  if (result == null || !context.mounted) return;
  try {
    await repository.acceptAppointment(
      appointment: appointment,
      doctorUserId: appointment.doctorUserId,
      scheduledAt: result.scheduledAt,
      meetingUrl: result.meetingUrl,
      doctorNote: result.note,
    );
    if (!context.mounted) return;
    showAppSnack(context, 'সময় নিশ্চিত হয়েছে, রোগীকে জানানো হবে');
  } catch (error) {
    if (!context.mounted) return;
    showAppSnack(context, dataErrorMessage(error), error: true);
  }
}

/// Decline flow with a mandatory short reason.
Future<void> rejectAppointmentFlow(
  BuildContext context, {
  required DoctorAppointment appointment,
  required DoctorRepository repository,
}) async {
  final reasonController = TextEditingController();
  final reason = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text(
        'বাতিলের কারণ',
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'রোগী এই কারণটি দেখতে পাবেন। সংক্ষেপে লিখুন।',
            style: TextStyle(fontSize: 11.5, color: DoctorPalette.muted),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: reasonController,
            maxLines: 3,
            maxLength: 300,
            autofocus: true,
            decoration: const InputDecoration(
              hintText: 'যেমন: এই সময়ে জরুরি অপারেশন আছে',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(
            'ফিরে যান',
            style: TextStyle(color: DoctorPalette.muted),
          ),
        ),
        TextButton(
          onPressed: () {
            final text = reasonController.text.trim();
            if (text.length < 4) return;
            Navigator.of(context).pop(text);
          },
          child: const Text(
            'বাতিল করুন',
            style: TextStyle(
              color: DoctorPalette.danger,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
  reasonController.dispose();
  if (reason == null || !context.mounted) return;
  try {
    await repository.cancelAppointment(
      appointment: appointment,
      doctorUserId: appointment.doctorUserId,
      reason: reason,
    );
    if (!context.mounted) return;
    showAppSnack(context, 'অ্যাপয়েন্টমেন্ট বাতিল হয়েছে');
  } catch (error) {
    if (!context.mounted) return;
    showAppSnack(context, dataErrorMessage(error), error: true);
  }
}

class _AcceptResult {
  const _AcceptResult({
    required this.scheduledAt,
    this.meetingUrl,
    this.note,
  });

  final DateTime scheduledAt;
  final String? meetingUrl;
  final String? note;
}

class _AcceptSheet extends StatefulWidget {
  const _AcceptSheet({required this.appointment});

  final DoctorAppointment appointment;

  @override
  State<_AcceptSheet> createState() => _AcceptSheetState();
}

class _AcceptSheetState extends State<_AcceptSheet> {
  DateTime _date = DateTime.now();
  TimeOfDay _time = const TimeOfDay(hour: 10, minute: 0);
  final _link = TextEditingController();
  final _note = TextEditingController();
  String? _error;

  @override
  void initState() {
    super.initState();
    final scheduled = widget.appointment.scheduledAt;
    if (scheduled != null) {
      _date = scheduled;
      _time = TimeOfDay.fromDateTime(scheduled);
    }
  }

  @override
  void dispose() {
    _link.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _time,
      helpText: 'সময় নির্বাচন করুন',
    );
    if (picked != null) setState(() => _time = picked);
  }

  void _confirm() {
    final scheduled = DateTime(
      _date.year,
      _date.month,
      _date.day,
      _time.hour,
      _time.minute,
    );
    if (scheduled.isBefore(DateTime.now().subtract(const Duration(minutes: 5)))) {
      setState(() => _error = 'অতীতের সময় নির্বাচন করা যাবে না।');
      return;
    }
    final link = _link.text.trim();
    if (link.isNotEmpty && !link.startsWith('http')) {
      setState(() => _error = 'মিটিং লিংকটি https:// দিয়ে শুরু হতে হবে।');
      return;
    }
    Navigator.of(context).pop(
      _AcceptResult(
        scheduledAt: scheduled,
        meetingUrl: link.isEmpty ? null : link,
        note: _note.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final days = List.generate(7, (index) {
      final base = DateTime.now().add(Duration(days: index));
      return DateTime(base.year, base.month, base.day);
    });
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: DoctorPalette.line,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'সময় নিশ্চিত করুন',
                style: DoctorText.title.copyWith(fontSize: 18),
              ),
              const SizedBox(height: 4),
              Text(
                '${widget.appointment.patientName} এর জন্য নতুন সময় নির্ধারণ করছেন।',
                style: DoctorText.caption,
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 68,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: days.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final day = days[index];
                    final selected = day.day == _date.day &&
                        day.month == _date.month &&
                        day.year == _date.year;
                    return GestureDetector(
                      onTap: () => setState(() => _date = day),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        width: 58,
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: selected
                              ? DoctorPalette.navy
                              : Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: selected
                                ? DoctorPalette.navy
                                : DoctorPalette.line,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              weekdayShortBn(day),
                              style: TextStyle(
                                fontSize: 9.5,
                                color: selected
                                    ? Colors.white70
                                    : DoctorPalette.muted,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              bnDigits(day.day),
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: selected
                                    ? Colors.white
                                    : DoctorPalette.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: SoftButton(
                      label: formatTimeBn(
                        DateTime(
                          _date.year,
                          _date.month,
                          _date.day,
                          _time.hour,
                          _time.minute,
                        ),
                      ),
                      icon: Icons.schedule_rounded,
                      height: 48,
                      onPressed: _pickTime,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SoftButton(
                      label: formatDateShortBn(_date),
                      icon: Icons.event_outlined,
                      height: 48,
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _date,
                          firstDate: DateTime.now(),
                          lastDate: DateTime.now().add(
                            const Duration(days: 180),
                          ),
                          helpText: 'তারিখ নির্বাচন করুন',
                        );
                        if (picked != null) setState(() => _date = picked);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Text(
                'Google Meet লিংক (ঐচ্ছিক)',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: DoctorPalette.ink,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _link,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  hintText: 'https://meet.google.com/...',
                  prefixIcon: Icon(Icons.link_rounded, size: 19),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'রোগীর জন্য নোট (ঐচ্ছিক)',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: DoctorPalette.ink,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _note,
                maxLines: 2,
                maxLength: 200,
                decoration: const InputDecoration(
                  hintText: 'যেমন: ১০ মিনিট আগে যুক্ত হবেন',
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 4),
                Text(
                  _error!,
                  style: const TextStyle(
                    color: DoctorPalette.danger,
                    fontSize: 11.5,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              PrimaryButton(
                label: 'নিশ্চিত করুন',
                icon: Icons.check_rounded,
                onPressed: _confirm,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
