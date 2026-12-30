import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/bn_format.dart';
import '../models/appointment.dart';
import '../models/doctor_profile.dart';
import '../models/prescription.dart';
import '../services/auth_service.dart';
import '../services/doctor_repository.dart';
import '../theme.dart';
import '../widgets/app_widgets.dart';

/// All prescriptions this doctor has written.
class PrescriptionsScreen extends StatelessWidget {
  const PrescriptionsScreen({
    super.key,
    required this.profile,
    required this.repository,
  });

  final DoctorProfile profile;
  final DoctorRepository repository;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('প্রেসক্রিপশন'),
        actions: [
          IconButton(
            tooltip: 'নতুন প্রেসক্রিপশন',
            onPressed: () => _newPrescription(context),
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      ),
      body: StreamBuilder<List<PrescriptionRecord>>(
        stream: repository.watchPrescriptions(doctorUserId: profile.userId),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return ErrorState(message: dataErrorMessage(snapshot.error!));
          }
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const LoadingState(label: 'প্রেসক্রিপশন লোড হচ্ছে…');
          }
          final items = snapshot.data ?? const <PrescriptionRecord>[];
          if (items.isEmpty) {
            return SingleChildScrollView(
              child: EmptyState(
                icon: Icons.description_outlined,
                title: 'এখনো কোনো প্রেসক্রিপশন লেখা হয়নি',
                message: 'কনসালটেশনের পর প্রেসক্রিপশন লিখে রোগীর রেকর্ডে সংরক্ষণ করুন।',
                actionLabel: 'নতুন প্রেসক্রিপশন',
                onAction: () => _newPrescription(context),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
            itemCount: items.length,
            separatorBuilder: (context, index) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final record = items[index];
              return AppCard(
                onTap: () => showPrescriptionSheet(context, record),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        InitialsAvatar(name: record.patientName, size: 40),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                record.patientName,
                                style: DoctorText.subtitle.copyWith(
                                  fontSize: 13.5,
                                ),
                              ),
                              Text(
                                record.createdAt == null
                                    ? ''
                                    : formatDateBn(record.createdAt!),
                                style: DoctorText.caption.copyWith(
                                  fontSize: 10.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        TagPill(
                          label: '${bnDigits(record.medicines.length)} ঔষধ',
                          tone: PillTone.info,
                          dense: true,
                        ),
                      ],
                    ),
                    if (record.diagnosis.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(
                        'রোগ নির্ণয়: ${record.diagnosis}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: DoctorText.body.copyWith(fontSize: 12),
                      ),
                    ],
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _newPrescription(BuildContext context) async {
    final appointment = await pickConfirmedAppointment(
      context,
      repository: repository,
      doctorUserId: profile.userId,
    );
    if (appointment == null || !context.mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PrescriptionEditorScreen(
          appointment: appointment,
          repository: repository,
          doctorName: profile.nameBn,
        ),
      ),
    );
  }
}

/// Lets the doctor choose which consultation a new prescription belongs to.
Future<DoctorAppointment?> pickConfirmedAppointment(
  BuildContext context, {
  required DoctorRepository repository,
  required String doctorUserId,
}) {
  return showModalBottomSheet<DoctorAppointment>(
    context: context,
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'কোন রোগীর জন্য?',
              style: DoctorText.title.copyWith(fontSize: 16),
            ),
            const SizedBox(height: 4),
            Text(
              'নিশ্চিত বা সম্পন্ন অ্যাপয়েন্টমেন্ট থেকে বেছে নিন।',
              style: DoctorText.caption,
            ),
            const SizedBox(height: 12),
            Flexible(
              child: StreamBuilder<List<DoctorAppointment>>(
                stream: repository.watchAppointments(doctorUserId),
                builder: (context, snapshot) {
                  final items = (snapshot.data ?? const <DoctorAppointment>[])
                      .where(
                        (item) => item.isConfirmed || item.isCompleted,
                      )
                      .toList();
                  if (items.isEmpty) {
                    return const EmptyState(
                      icon: Icons.event_busy_outlined,
                      title: 'উপযুক্ত অ্যাপয়েন্টমেন্ট নেই',
                      message: 'প্রেসক্রিপশন লেখার আগে সময় নিশ্চিত হওয়া '
                          'অ্যাপয়েন্টমেন্ট থাকতে হবে।',
                      compact: true,
                    );
                  }
                  return ListView.separated(
                    shrinkWrap: true,
                    itemCount: items.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final item = items[index];
                      return AppCard(
                        padding: const EdgeInsets.all(12),
                        onTap: () => Navigator.of(context).pop(item),
                        child: Row(
                          children: [
                            InitialsAvatar(name: item.patientName, size: 36),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.patientName,
                                    style: DoctorText.subtitle.copyWith(
                                      fontSize: 13,
                                    ),
                                  ),
                                  Text(
                                    item.scheduledAt == null
                                        ? item.statusLabel
                                        : '${formatDateShortBn(item.scheduledAt!)} • '
                                              '${formatTimeBn(item.scheduledAt!)}',
                                    style: DoctorText.caption.copyWith(
                                      fontSize: 10.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: DoctorPalette.muted,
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
      ),
    ),
  );
}

/// Read-only prescription sheet used from the list.
void showPrescriptionSheet(BuildContext context, PrescriptionRecord record) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.92,
      builder: (context, controller) => ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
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
            'প্রেসক্রিপশন',
            style: DoctorText.title.copyWith(fontSize: 18),
          ),
          const SizedBox(height: 2),
          Text(
            '${record.patientName} • '
            '${record.createdAt == null ? '' : formatDateBn(record.createdAt!)}',
            style: DoctorText.caption,
          ),
          const SizedBox(height: 16),
          if (record.diagnosis.isNotEmpty)
            _SectionText(label: 'রোগ নির্ণয়', value: record.diagnosis),
          const SizedBox(height: 12),
          const Text(
            'ঔষধ',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: DoctorPalette.ink,
            ),
          ),
          const SizedBox(height: 8),
          if (record.medicines.isEmpty)
            const Text(
              'কোনো ঔষধ যোগ করা হয়নি',
              style: TextStyle(fontSize: 11.5, color: DoctorPalette.muted),
            )
          else
            for (final medicine in record.medicines)
              Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: AppCard(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        medicine.name,
                        style: DoctorText.subtitle.copyWith(fontSize: 13),
                      ),
                      if (medicine.dosage.isNotEmpty ||
                          medicine.duration.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Text(
                            [
                              if (medicine.dosage.isNotEmpty) medicine.dosage,
                              if (medicine.duration.isNotEmpty)
                                medicine.duration,
                            ].join(' • '),
                            style: DoctorText.caption.copyWith(fontSize: 11),
                          ),
                        ),
                      if (medicine.instruction.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Text(
                            medicine.instruction,
                            style: DoctorText.body.copyWith(fontSize: 11.5),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          if (record.advice.isNotEmpty) ...[
            const SizedBox(height: 8),
            _SectionText(label: 'পরামর্শ', value: record.advice),
          ],
          if (record.followUpDate != null) ...[
            const SizedBox(height: 10),
            _SectionText(
              label: 'পরবর্তী সাক্ষাৎ',
              value: formatDateBn(record.followUpDate!),
            ),
          ],
          const SizedBox(height: 18),
          Text(
            'লিখেছেন: ${record.doctorName}',
            style: const TextStyle(
              fontSize: 11,
              color: DoctorPalette.muted,
            ),
          ),
        ],
      ),
    ),
  );
}

class _SectionText extends StatelessWidget {
  const _SectionText({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: DoctorPalette.muted,
          ),
        ),
        const SizedBox(height: 3),
        Text(value, style: DoctorText.body.copyWith(fontSize: 12.5)),
      ],
    );
  }
}

/// Prescription editor bound to one appointment.
class PrescriptionEditorScreen extends StatefulWidget {
  const PrescriptionEditorScreen({
    super.key,
    required this.appointment,
    required this.repository,
    this.doctorName,
  });

  final DoctorAppointment appointment;
  final DoctorRepository repository;
  final String? doctorName;

  @override
  State<PrescriptionEditorScreen> createState() =>
      _PrescriptionEditorScreenState();
}

class _PrescriptionEditorScreenState extends State<PrescriptionEditorScreen> {
  final _diagnosis = TextEditingController();
  final _advice = TextEditingController();
  final List<_MedicineDraft> _medicines = [_MedicineDraft()];
  late String _doctorName = widget.doctorName ?? '';
  DateTime? _followUp;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (_doctorName.isEmpty) {
      widget.repository
          .watchProfile(widget.appointment.doctorUserId)
          .first
          .then((profile) {
            if (!mounted || profile == null) return;
            setState(() => _doctorName = profile.nameBn);
          })
          .catchError((_) {});
    }
  }

  @override
  void dispose() {
    _diagnosis.dispose();
    _advice.dispose();
    for (final medicine in _medicines) {
      medicine.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final lines = _medicines
        .map((item) => item.toLine())
        .where((line) => !line.isEmpty)
        .toList();
    if (lines.isEmpty) {
      setState(() => _error = 'কমপক্ষে একটি ঔষধের নাম লিখুন।');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.repository.savePrescription(
        PrescriptionRecord(
          appointmentId: widget.appointment.id,
          userId: widget.appointment.patientUserId,
          patientName: widget.appointment.patientName,
          doctorUserId: widget.appointment.doctorUserId,
          doctorName: _doctorName.isEmpty ? 'ডাক্তার' : _doctorName,
          diagnosis: _diagnosis.text,
          advice: _advice.text,
          medicines: lines,
          followUpDate: _followUp,
        ),
      );
      if (!mounted) return;
      showAppSnack(context, 'প্রেসক্রিপশন সংরক্ষণ হয়েছে');
      Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = dataErrorMessage(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('নতুন প্রেসক্রিপশন')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
        children: [
          AppCard(
            child: Row(
              children: [
                InitialsAvatar(name: widget.appointment.patientName, size: 42),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.appointment.patientName,
                        style: DoctorText.subtitle.copyWith(fontSize: 13.5),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.appointment.scheduledAt == null
                            ? 'সময় নির্ধারিত হয়নি'
                            : formatDateBn(widget.appointment.scheduledAt!),
                        style: DoctorText.caption.copyWith(fontSize: 11),
                      ),
                    ],
                  ),
                ),
                const TagPill(
                  label: 'কনসালটেশন',
                  tone: PillTone.info,
                  dense: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'রোগ নির্ণয়',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: DoctorPalette.ink,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _diagnosis,
            maxLines: 2,
            decoration: const InputDecoration(
              hintText: 'যেমন: তীব্র টনসিলাইটিস',
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'ঔষধ',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: DoctorPalette.ink,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: () =>
                    setState(() => _medicines.add(_MedicineDraft())),
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 30),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: const Icon(Icons.add_rounded, size: 15),
                label: const Text(
                  'ঔষধ যোগ করুন',
                  style: TextStyle(fontSize: 11.5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (var index = 0; index < _medicines.length; index += 1)
            _MedicineCard(
              key: ValueKey(_medicines[index]),
              draft: _medicines[index],
              index: index,
              canRemove: _medicines.length > 1,
              onRemove: () => setState(() {
                final removed = _medicines.removeAt(index);
                removed.dispose();
              }),
            ),
          const SizedBox(height: 8),
          const Text(
            'পরামর্শ',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: DoctorPalette.ink,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _advice,
            maxLines: 4,
            maxLength: 1000,
            decoration: const InputDecoration(
              hintText: 'বিশ্রাম, পানি পান, খাদ্যাভ্যাস ইত্যাদি।',
            ),
          ),
          const SizedBox(height: 6),
          GestureDetector(
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: DateTime.now().add(const Duration(days: 7)),
                firstDate: DateTime.now(),
                lastDate: DateTime.now().add(const Duration(days: 365)),
                helpText: 'পরবর্তী সাক্ষাতের তারিখ',
              );
              if (picked != null) setState(() => _followUp = picked);
            },
            child: AppCard(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  const Icon(
                    Icons.event_repeat_outlined,
                    size: 18,
                    color: DoctorPalette.teal,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _followUp == null
                          ? 'পরবর্তী সাক্ষাতের তারিখ (ঐচ্ছিক)'
                          : formatDateBn(_followUp!),
                      style: TextStyle(
                        fontSize: 12.5,
                        color: _followUp == null
                            ? DoctorPalette.muted
                            : DoctorPalette.ink,
                        fontWeight: _followUp == null
                            ? FontWeight.w400
                            : FontWeight.w600,
                      ),
                    ),
                  ),
                  if (_followUp != null)
                    GestureDetector(
                      onTap: () => setState(() => _followUp = null),
                      child: const Icon(
                        Icons.close_rounded,
                        size: 16,
                        color: DoctorPalette.muted,
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              style: const TextStyle(
                color: DoctorPalette.danger,
                fontSize: 12,
              ),
            ),
          ],
          const SizedBox(height: 18),
          PrimaryButton(
            label: 'প্রেসক্রিপশন সংরক্ষণ করুন',
            icon: Icons.save_outlined,
            loading: _saving,
            onPressed: _saving ? null : _save,
          ),
          const SizedBox(height: 8),
          const Center(
            child: Text(
              'সংরক্ষণের পর রোগী তার অ্যাকাউন্টে প্রেসক্রিপশনটি দেখতে পাবেন।',
              style: TextStyle(fontSize: 10, color: DoctorPalette.muted),
            ),
          ),
        ],
      ),
    );
  }
}

class _MedicineDraft {
  final name = TextEditingController();
  final dosage = TextEditingController();
  final duration = TextEditingController();
  final instruction = TextEditingController();

  MedicineLine toLine() => MedicineLine(
    name: name.text.trim(),
    dosage: dosage.text.trim(),
    duration: duration.text.trim(),
    instruction: instruction.text.trim(),
  );

  void dispose() {
    name.dispose();
    dosage.dispose();
    duration.dispose();
    instruction.dispose();
  }
}

class _MedicineCard extends StatelessWidget {
  const _MedicineCard({
    super.key,
    required this.draft,
    required this.index,
    required this.canRemove,
    required this.onRemove,
  });

  final _MedicineDraft draft;
  final int index;
  final bool canRemove;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 11,
                  backgroundColor: DoctorPalette.mintSoft,
                  child: Text(
                    bnDigits(index + 1),
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: DoctorPalette.teal,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'ঔষধ',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: DoctorPalette.ink,
                    ),
                  ),
                ),
                if (canRemove)
                  GestureDetector(
                    onTap: onRemove,
                    child: const Icon(
                      Icons.delete_outline_rounded,
                      size: 17,
                      color: DoctorPalette.danger,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: draft.name,
              decoration: const InputDecoration(
                hintText: 'ঔষধের নাম ও শক্তি',
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: draft.dosage,
                    decoration: const InputDecoration(
                      hintText: 'সেবন: ১+০+১',
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: draft.duration,
                    inputFormatters: [LengthLimitingTextInputFormatter(40)],
                    decoration: const InputDecoration(
                      hintText: 'কত দিন: ৭ দিন',
                      isDense: true,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: draft.instruction,
              decoration: const InputDecoration(
                hintText: 'নির্দেশনা (খাবারের পর)',
                isDense: true,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
