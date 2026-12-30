import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/bn_format.dart';
import '../models/appointment.dart';
import '../services/auth_service.dart';
import '../services/doctor_repository.dart';
import '../theme.dart';
import '../widgets/app_widgets.dart';
import 'chat_screens.dart';
import 'prescription_screen.dart';

/// The consultation room: a focused dark workspace with the patient's details,
/// the join-meeting action, in-call controls and the two clinical actions
/// (prescription, chat) that belong to a live consultation.
class ConsultationRoomScreen extends StatefulWidget {
  const ConsultationRoomScreen({
    super.key,
    required this.appointment,
    required this.repository,
  });

  final DoctorAppointment appointment;
  final DoctorRepository repository;

  @override
  State<ConsultationRoomScreen> createState() => _ConsultationRoomScreenState();
}

class _ConsultationRoomScreenState extends State<ConsultationRoomScreen> {
  Timer? _timer;
  Duration _elapsed = Duration.zero;
  bool _muted = false;
  bool _cameraOn = true;
  bool _speaker = true;
  bool _opening = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _elapsed += const Duration(seconds: 1));
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _joinMeeting() async {
    final url = widget.appointment.meetingUrl;
    if (url == null || url.isEmpty) {
      showAppSnack(context, 'এই অ্যাপয়েন্টমেন্টে কোনো মিটিং লিংক নেই', error: true);
      return;
    }
    setState(() => _opening = true);
    try {
      final opened = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
      if (!mounted) return;
      if (!opened) {
        showAppSnack(
          context,
          'মিটিং লিংক খোলা যায়নি। লিংকটি কপি করে ব্রাউজারে খুলুন।',
          error: true,
        );
      }
    } catch (error) {
      if (!mounted) return;
      showAppSnack(context, 'লিংক খোলা যায়নি: $error', error: true);
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  Future<void> _finish() async {
    final confirmed = await confirmDialog(
      context,
      title: 'কনসালটেশন শেষ করবেন?',
      message: 'সেশন সম্পন্ন হিসেবে চিহ্নিত হবে এবং আয়ের হিসাবে যুক্ত হবে।',
      confirmLabel: 'শেষ করুন',
    );
    if (!confirmed || !mounted) return;
    try {
      await widget.repository.completeAppointment(
        appointment: widget.appointment,
        doctorUserId: widget.appointment.doctorUserId,
      );
      if (!mounted) return;
      showAppSnack(context, 'কনসালটেশন সম্পন্ন হয়েছে');
      Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      showAppSnack(context, dataErrorMessage(error), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final appointment = widget.appointment;
    return Scaffold(
      backgroundColor: DoctorPalette.navyDeep,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 12, 6),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: Colors.white,
                      size: 26,
                    ),
                  ),
                  const Expanded(
                    child: Text(
                      'কনসালটেশন রুম',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: const BoxDecoration(
                            color: DoctorPalette.mintBright,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          durationBn(_elapsed),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
                child: Column(
                  children: [
                    Container(
                      height: 260,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0xFF123B63), Color(0xFF0B2545)],
                        ),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.08),
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          InitialsAvatar(
                            name: appointment.patientName,
                            size: 76,
                            background: Colors.white.withValues(alpha: 0.10),
                            foreground: DoctorPalette.mintBright,
                          ),
                          const SizedBox(height: 14),
                          Text(
                            appointment.patientName,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _cameraOn
                                ? 'ভিডিও প্রস্তুত • Google Meet এ যোগ দিন'
                                : 'ক্যামেরা বন্ধ আছে',
                            style: const TextStyle(
                              color: Color(0xFFA9C2D6),
                              fontSize: 11.5,
                            ),
                          ),
                          const SizedBox(height: 18),
                          SizedBox(
                            width: 210,
                            child: PrimaryButton(
                              label: 'Google Meet এ যোগ দিন',
                              icon: Icons.videocam_rounded,
                              height: 46,
                              loading: _opening,
                              onPressed: appointment.canJoinVideo
                                  ? _joinMeeting
                                  : null,
                            ),
                          ),
                          if (!appointment.canJoinVideo)
                            const Padding(
                              padding: EdgeInsets.only(top: 8),
                              child: Text(
                                'মিটিং লিংক এখনো যোগ করা হয়নি',
                                style: TextStyle(
                                  color: Color(0xFF8FA9BE),
                                  fontSize: 10.5,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _CallControl(
                          icon: _muted
                              ? Icons.mic_off_rounded
                              : Icons.mic_none_rounded,
                          label: _muted ? 'আনমিউট' : 'মিউট',
                          active: _muted,
                          onTap: () => setState(() => _muted = !_muted),
                        ),
                        const SizedBox(width: 14),
                        _CallControl(
                          icon: _cameraOn
                              ? Icons.videocam_outlined
                              : Icons.videocam_off_outlined,
                          label: _cameraOn ? 'ক্যামেরা' : 'বন্ধ',
                          active: !_cameraOn,
                          onTap: () => setState(() => _cameraOn = !_cameraOn),
                        ),
                        const SizedBox(width: 14),
                        _CallControl(
                          icon: _speaker
                              ? Icons.volume_up_outlined
                              : Icons.volume_off_outlined,
                          label: _speaker ? 'স্পিকার' : 'নিঃশব্দ',
                          active: !_speaker,
                          onTap: () => setState(() => _speaker = !_speaker),
                        ),
                        const SizedBox(width: 14),
                        _CallControl(
                          icon: Icons.call_end_rounded,
                          label: 'শেষ',
                          danger: true,
                          onTap: _finish,
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.all(15),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.08),
                        ),
                      ),
                      child: Column(
                        children: [
                          _RoomInfo(
                            icon: Icons.event_outlined,
                            label: 'নির্ধারিত সময়',
                            value: appointment.scheduledAt == null
                                ? '—'
                                : '${formatDateShortBn(appointment.scheduledAt!)} • '
                                      '${formatTimeBn(appointment.scheduledAt!)}',
                          ),
                          const SizedBox(height: 10),
                          _RoomInfo(
                            icon: Icons.payments_outlined,
                            label: 'ফি',
                            value: formatTaka(
                              appointment.feeCents,
                              currency: appointment.currency,
                            ),
                          ),
                          if (appointment.patientNote.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            _RoomInfo(
                              icon: Icons.notes_outlined,
                              label: 'রোগীর নোট',
                              value: appointment.patientNote,
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: SoftButton(
                            label: 'প্রেসক্রিপশন',
                            icon: Icons.description_outlined,
                            height: 46,
                            foreground: Colors.white,
                            background: Colors.white.withValues(alpha: 0.08),
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => PrescriptionEditorScreen(
                                  appointment: appointment,
                                  repository: widget.repository,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: SoftButton(
                            label: 'চ্যাট',
                            icon: Icons.forum_outlined,
                            height: 46,
                            foreground: Colors.white,
                            background: Colors.white.withValues(alpha: 0.08),
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => ChatThreadScreen(
                                  appointmentId: appointment.id,
                                  patientUserId: appointment.patientUserId,
                                  patientName: appointment.patientName,
                                  doctorUserId: appointment.doctorUserId,
                                  repository: widget.repository,
                                  appointment: appointment,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'নোট: RelaxMet নিজস্ব ভিডিও রুম এখনো চালু হয়নি, তাই '
                      'কনসালটেশন Google Meet লিংকে অনুষ্ঠিত হয়।',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.45),
                        fontSize: 10,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CallControl extends StatelessWidget {
  const _CallControl({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final background = danger
        ? const Color(0xFFE2574C)
        : active
        ? Colors.white
        : Colors.white.withValues(alpha: 0.10);
    final foreground = danger
        ? Colors.white
        : active
        ? DoctorPalette.navy
        : Colors.white;
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: background,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: foreground, size: 22),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: const TextStyle(color: Color(0xFFA9C2D6), fontSize: 10),
          ),
        ],
      ),
    );
  }
}

class _RoomInfo extends StatelessWidget {
  const _RoomInfo({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 15, color: DoctorPalette.mint),
        const SizedBox(width: 8),
        Text(
          '$label: ',
          style: const TextStyle(color: Color(0xFF8FA9BE), fontSize: 11),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}
