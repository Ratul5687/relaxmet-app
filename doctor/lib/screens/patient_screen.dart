import 'package:flutter/material.dart';

import '../l10n/bn_format.dart';
import '../models/appointment.dart';
import '../models/prescription.dart';
import '../services/auth_service.dart';
import '../services/doctor_repository.dart';
import '../theme.dart';
import '../widgets/app_widgets.dart';
import 'appointment_detail_screen.dart';
import 'prescription_screen.dart';

/// Patient record built from the doctor's own appointments and prescriptions.
/// Nothing outside this doctor's relationship with the patient is shown.
class PatientProfileScreen extends StatefulWidget {
  const PatientProfileScreen({
    super.key,
    required this.appointment,
    required this.repository,
  });

  final DoctorAppointment appointment;
  final DoctorRepository repository;

  @override
  State<PatientProfileScreen> createState() => _PatientProfileScreenState();
}

class _PatientProfileScreenState extends State<PatientProfileScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final patientId = widget.appointment.patientUserId;
    return Scaffold(
      body: StreamBuilder<List<DoctorAppointment>>(
        stream: widget.repository.watchAppointments(
          widget.appointment.doctorUserId,
        ),
        builder: (context, appointmentSnapshot) {
          final history = (appointmentSnapshot.data ?? const <DoctorAppointment>[])
              .where((item) => item.patientUserId == patientId)
              .toList();
          final completed = history.where((item) => item.isCompleted).length;
          return StreamBuilder<List<PrescriptionRecord>>(
            stream: widget.repository.watchPrescriptions(
              doctorUserId: widget.appointment.doctorUserId,
              patientUserId: patientId,
            ),
            builder: (context, prescriptionSnapshot) {
              final prescriptions =
                  prescriptionSnapshot.data ?? const <PrescriptionRecord>[];
              return Column(
                children: [
                  GradientHeader(
                    padding: const EdgeInsets.fromLTRB(12, 10, 20, 22),
                    child: Column(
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
                                'রোগীর প্রোফাইল',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            IconButton(
                              onPressed: () => openAppointmentById(
                                context,
                                widget.repository,
                                widget.appointment.id,
                              ),
                              icon: const Icon(
                                Icons.receipt_long_outlined,
                                color: Colors.white,
                                size: 20,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        InitialsAvatar(
                          name: widget.appointment.patientName,
                          size: 64,
                          background: Colors.white.withValues(alpha: 0.14),
                          foreground: DoctorPalette.mintBright,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          widget.appointment.patientName,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          widget.appointment.patientContact,
                          style: const TextStyle(
                            color: Color(0xFFBCD2E2),
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
                    child: Row(
                      children: [
                        _tabChip(0, 'সারসংক্ষেপ'),
                        const SizedBox(width: 8),
                        _tabChip(1, 'রেকর্ড (${bnDigits(prescriptions.length)})'),
                        const SizedBox(width: 8),
                        _tabChip(2, 'ইতিহাস (${bnDigits(history.length)})'),
                      ],
                    ),
                  ),
                  Expanded(
                    child: _tab == 0
                        ? _Summary(
                            appointment: widget.appointment,
                            completed: completed,
                            total: history.length,
                            prescriptions: prescriptions.length,
                          )
                        : _tab == 1
                        ? _Records(prescriptions: prescriptions)
                        : _History(history: history, repository: widget.repository),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget _tabChip(int index, String label) {
    final selected = _tab == index;
    return GestureDetector(
      onTap: () => setState(() => _tab = index),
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
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : DoctorPalette.ink,
          ),
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({
    required this.appointment,
    required this.completed,
    required this.total,
    required this.prescriptions,
  });

  final DoctorAppointment appointment;
  final int completed;
  final int total;
  final int prescriptions;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
      children: [
        Row(
          children: [
            Expanded(child: _stat('মোট ভিজিট', bnDigits(total))),
            const SizedBox(width: 10),
            Expanded(child: _stat('সম্পন্ন', bnDigits(completed))),
            const SizedBox(width: 10),
            Expanded(child: _stat('প্রেসক্রিপশন', bnDigits(prescriptions))),
          ],
        ),
        const SizedBox(height: 16),
        const SectionHeading(title: 'সাম্প্রতিক অ্যাপয়েন্টমেন্ট'),
        AppCard(
          child: Column(
            children: [
              InfoRow(
                icon: Icons.event_outlined,
                label: 'নির্ধারিত সময়',
                value: appointment.scheduledAt == null
                    ? '—'
                    : '${formatDateBn(appointment.scheduledAt!)} • '
                          '${formatTimeBn(appointment.scheduledAt!)}',
              ),
              const Divider(),
              InfoRow(
                icon: Icons.straighten_rounded,
                label: 'কনসালটেশনের ধরন',
                value: appointment.methodLabel,
              ),
              const Divider(),
              InfoRow(
                icon: Icons.payments_outlined,
                label: 'ফি',
                value: formatTaka(
                  appointment.feeCents,
                  currency: appointment.currency,
                ),
              ),
              const Divider(),
              InfoRow(
                icon: Icons.flag_outlined,
                label: 'অবস্থা',
                value: appointment.statusLabel,
              ),
            ],
          ),
        ),
        if (appointment.patientNote.isNotEmpty) ...[
          const SizedBox(height: 14),
          const SectionHeading(title: 'রোগীর নোট'),
          AppCard(
            child: Text(
              appointment.patientNote,
              style: DoctorText.body.copyWith(fontSize: 12.5),
            ),
          ),
        ],
      ],
    );
  }

  Widget _stat(String label, String value) {
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: DoctorPalette.navy,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(fontSize: 10, color: DoctorPalette.muted),
          ),
        ],
      ),
    );
  }
}

class _Records extends StatelessWidget {
  const _Records({required this.prescriptions});

  final List<PrescriptionRecord> prescriptions;

  @override
  Widget build(BuildContext context) {
    if (prescriptions.isEmpty) {
      return const SingleChildScrollView(
        child: EmptyState(
          icon: Icons.description_outlined,
          title: 'কোনো প্রেসক্রিপশন নেই',
          message: 'এই রোগীর জন্য এখনো প্রেসক্রিপশন লেখা হয়নি।',
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
      itemCount: prescriptions.length,
      separatorBuilder: (context, index) => const SizedBox(height: 9),
      itemBuilder: (context, index) {
        final record = prescriptions[index];
        return AppCard(
          onTap: () => showPrescriptionSheet(context, record),
          child: Row(
            children: [
              const RoundIcon(
                icon: Icons.description_outlined,
                tone: DoctorPalette.blue,
                size: 38,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      record.diagnosis.isEmpty
                          ? 'প্রেসক্রিপশন'
                          : record.diagnosis,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DoctorText.subtitle.copyWith(fontSize: 12.5),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      record.createdAt == null
                          ? '${bnDigits(record.medicines.length)} ঔষধ'
                          : '${formatDateShortBn(record.createdAt!)} • '
                                '${bnDigits(record.medicines.length)} ঔষধ',
                      style: DoctorText.caption.copyWith(fontSize: 10.5),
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
  }
}

class _History extends StatelessWidget {
  const _History({required this.history, required this.repository});

  final List<DoctorAppointment> history;
  final DoctorRepository repository;

  @override
  Widget build(BuildContext context) {
    if (history.isEmpty) {
      return const SingleChildScrollView(
        child: EmptyState(
          icon: Icons.history_rounded,
          title: 'কোনো ইতিহাস নেই',
          message: 'এই রোগীর সাথে আপনার কোনো অ্যাপয়েন্টমেন্ট পাওয়া যায়নি।',
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
      itemCount: history.length,
      separatorBuilder: (context, index) => const SizedBox(height: 9),
      itemBuilder: (context, index) {
        final item = history[index];
        return AppCard(
          onTap: () => openAppointmentById(context, repository, item.id),
          child: Row(
            children: [
              Column(
                children: [
                  Text(
                    item.scheduledAt == null
                        ? '—'
                        : bnDigits(item.scheduledAt!.day),
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: DoctorPalette.navy,
                    ),
                  ),
                  Text(
                    item.scheduledAt == null
                        ? ''
                        : formatDateShortBn(item.scheduledAt!).split(' ').last,
                    style: const TextStyle(
                      fontSize: 9,
                      color: DoctorPalette.muted,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 12),
              Container(width: 1, height: 32, color: DoctorPalette.line),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.statusLabel,
                      style: DoctorText.subtitle.copyWith(fontSize: 12.5),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${item.methodShort} • '
                      '${formatTaka(item.feeCents, currency: item.currency)}',
                      style: DoctorText.caption.copyWith(fontSize: 10.5),
                    ),
                  ],
                ),
              ),
              const TagPill(
                label: 'বিস্তারিত',
                tone: PillTone.neutral,
                dense: true,
              ),
            ],
          ),
        );
      },
    );
  }
}
