import 'package:flutter/material.dart';

import '../l10n/bn_format.dart';
import '../models/appointment.dart';
import '../models/doctor_profile.dart';
import '../services/doctor_repository.dart';
import '../services/auth_service.dart';
import '../theme.dart';
import '../widgets/app_widgets.dart';
import 'appointment_detail_screen.dart';
import 'chat_screens.dart';

/// Notification taps land here: the detail screen is opened with the live
/// appointment stream so a deleted or reassigned record never shows stale data.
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

/// All appointments assigned to the doctor, split into the three tabs the
/// reference design uses.
class AppointmentsScreen extends StatefulWidget {
  const AppointmentsScreen({
    super.key,
    required this.profile,
    required this.repository,
  });

  final DoctorProfile profile;
  final DoctorRepository repository;

  @override
  State<AppointmentsScreen> createState() => _AppointmentsScreenState();
}

class _AppointmentsScreenState extends State<AppointmentsScreen> {
  AppointmentTab _tab = AppointmentTab.upcoming;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<DoctorAppointment>>(
      stream: widget.repository.watchAppointments(widget.profile.userId),
      builder: (context, snapshot) {
        final all = snapshot.data ?? const <DoctorAppointment>[];
        final counts = {
          for (final tab in AppointmentTab.values)
            tab: all.where((item) => item.tab == tab).length,
        };
        final filtered = all
            .where((item) => item.tab == _tab)
            .where((item) {
              if (_query.trim().isEmpty) return true;
              final needle = _query.trim().toLowerCase();
              return item.patientName.toLowerCase().contains(needle) ||
                  item.patientContact.toLowerCase().contains(needle);
            })
            .toList();
        return Column(
          children: [
            _Header(counts: counts, total: all.length),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
              child: Column(
                children: [
                  _SearchField(
                    onChanged: (value) => setState(() => _query = value),
                  ),
                  const SizedBox(height: 12),
                  _TabBar(
                    selected: _tab,
                    counts: counts,
                    onSelected: (tab) => setState(() => _tab = tab),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Builder(
                builder: (context) {
                  if (snapshot.hasError) {
                    return ErrorState(message: dataErrorMessage(snapshot.error!));
                  }
                  if (snapshot.connectionState == ConnectionState.waiting &&
                      !snapshot.hasData) {
                    return const LoadingState(label: 'অ্যাপয়েন্টমেন্ট লোড হচ্ছে…');
                  }
                  if (filtered.isEmpty) {
                    return SingleChildScrollView(
                      child: EmptyState(
                        icon: _tab == AppointmentTab.upcoming
                            ? Icons.event_note_outlined
                            : _tab == AppointmentTab.completed
                            ? Icons.task_alt_rounded
                            : Icons.cancel_outlined,
                        title: _query.isNotEmpty
                            ? 'কোনো ফলাফল পাওয়া যায়নি'
                            : switch (_tab) {
                                AppointmentTab.upcoming =>
                                  'আসন্ন কোনো অ্যাপয়েন্টমেন্ট নেই',
                                AppointmentTab.completed =>
                                  'এখনো কোনো কনসালটেশন সম্পন্ন হয়নি',
                                AppointmentTab.cancelled =>
                                  'বাতিল হওয়া অ্যাপয়েন্টমেন্ট নেই',
                              },
                        message: _query.isNotEmpty
                            ? 'অন্য নাম বা মোবাইল নম্বর দিয়ে খুঁজুন।'
                            : 'রোগী বুক করলে অ্যাপয়েন্টমেন্টটি এখানে স্বয়ংক্রিয়ভাবে '
                                  'যুক্ত হবে এবং পুশ নোটিফিকেশন আসবে।',
                      ),
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
                    itemCount: filtered.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 10),
                    itemBuilder: (context, index) => AppointmentCard(
                      appointment: filtered[index],
                      repository: widget.repository,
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
}

class _Header extends StatelessWidget {
  const _Header({required this.counts, required this.total});

  final Map<AppointmentTab, int> counts;
  final int total;

  @override
  Widget build(BuildContext context) {
    return GradientHeader(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'অ্যাপয়েন্টমেন্ট',
            style: TextStyle(
              color: Colors.white,
              fontSize: 21,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            total == 0
                ? 'এখনো কোনো বুকিং আসেনি'
                : 'মোট ${bnDigits(total)}টি বুকিং • '
                      '${bnDigits(counts[AppointmentTab.upcoming] ?? 0)}টি আসন্ন',
            style: const TextStyle(
              color: Color(0xFFBCD2E2),
              fontSize: 11.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.onChanged});

  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      onChanged: onChanged,
      decoration: InputDecoration(
        hintText: 'রোগীর নাম বা নম্বর দিয়ে খুঁজুন',
        prefixIcon: const Icon(Icons.search_rounded, size: 19),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(color: DoctorPalette.line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(color: DoctorPalette.line),
        ),
      ),
    );
  }
}

class _TabBar extends StatelessWidget {
  const _TabBar({
    required this.selected,
    required this.counts,
    required this.onSelected,
  });

  final AppointmentTab selected;
  final Map<AppointmentTab, int> counts;
  final ValueChanged<AppointmentTab> onSelected;

  static const _labels = {
    AppointmentTab.upcoming: 'আসন্ন',
    AppointmentTab.completed: 'সম্পন্ন',
    AppointmentTab.cancelled: 'বাতিল',
  };

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFEDF1EF),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Row(
        children: [
          for (final tab in AppointmentTab.values)
            Expanded(
              child: GestureDetector(
                onTap: () => onSelected(tab),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selected == tab ? Colors.white : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: selected == tab
                        ? const [
                            BoxShadow(
                              color: Color(0x0F0B2545),
                              blurRadius: 8,
                              offset: Offset(0, 2),
                            ),
                          ]
                        : null,
                  ),
                  child: Text(
                    '${_labels[tab]} (${bnDigits(counts[tab] ?? 0)})',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: selected == tab
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: selected == tab
                          ? DoctorPalette.navy
                          : DoctorPalette.muted,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Shared appointment row used by the list, the dashboard and the patient view.
class AppointmentCard extends StatelessWidget {
  const AppointmentCard({
    super.key,
    required this.appointment,
    required this.repository,
  });

  final DoctorAppointment appointment;
  final DoctorRepository repository;

  @override
  Widget build(BuildContext context) {
    final tone = appointment.isCompleted
        ? PillTone.neutral
        : appointment.isCancelled
        ? PillTone.danger
        : appointment.needsAction
        ? PillTone.pending
        : PillTone.success;
    return AppCard(
      padding: const EdgeInsets.all(14),
      onTap: () => openAppointmentById(context, repository, appointment.id),
      child: Column(
        children: [
          Row(
            children: [
              InitialsAvatar(name: appointment.patientName, size: 42),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      appointment.patientName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DoctorText.subtitle.copyWith(fontSize: 14),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      appointment.patientContact,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DoctorText.caption.copyWith(fontSize: 11),
                    ),
                  ],
                ),
              ),
              TagPill(label: appointment.statusLabel, tone: tone, dense: true),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            decoration: BoxDecoration(
              color: const Color(0xFFF5F8F6),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.schedule_rounded,
                  size: 14,
                  color: DoctorPalette.teal,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    appointment.scheduledAt == null
                        ? 'সময় নির্ধারিত হয়নি'
                        : '${formatDateShortBn(appointment.scheduledAt!)} • '
                              '${formatTimeBn(appointment.scheduledAt!)}',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: DoctorPalette.ink,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Icon(
                  appointment.isOnline
                      ? Icons.videocam_outlined
                      : Icons.local_hospital_outlined,
                  size: 14,
                  color: DoctorPalette.muted,
                ),
                const SizedBox(width: 4),
                Text(
                  appointment.methodShort,
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: DoctorPalette.muted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 11),
          Row(
            children: [
              Expanded(
                child: SoftButton(
                  label: 'বিস্তারিত',
                  height: 40,
                  onPressed: () =>
                      openAppointmentById(context, repository, appointment.id),
                ),
              ),
              if (appointment.canChat) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: SoftButton(
                    label: 'চ্যাট',
                    icon: Icons.forum_outlined,
                    height: 40,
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
                ),
              ],
              if (appointment.needsAction) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: PrimaryButton(
                    label: 'গ্রহণ',
                    height: 40,
                    onPressed: () => acceptAppointmentFlow(
                      context,
                      appointment: appointment,
                      repository: repository,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
