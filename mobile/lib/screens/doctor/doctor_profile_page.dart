import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../../data/remote_content.dart';
import 'doctor_booking_page.dart';
import 'doctor_ui.dart';

/// Full doctor profile. Every section is rendered only when the admin-managed
/// record actually contains that information; nothing is invented.
class DoctorProfilePage extends StatelessWidget {
  const DoctorProfilePage({
    super.key,
    required this.doctor,
    required this.slots,
  });

  final RemoteProfessional doctor;
  final List<RemoteAvailabilitySlot> slots;

  @override
  Widget build(BuildContext context) {
    final bengali = Localizations.localeOf(context).languageCode == 'bn';
    final openSlots =
        slots.where((slot) => slot.startAt.isAfter(DateTime.now())).toList()
          ..sort((a, b) => a.startAt.compareTo(b.startAt));
    final today = DateTime.now();
    final todaySlots = openSlots
        .where(
          (slot) =>
              slot.startAt.toLocal().year == today.year &&
              slot.startAt.toLocal().month == today.month &&
              slot.startAt.toLocal().day == today.day,
        )
        .toList();
    final bio = doctor.bio(bengali).trim();
    final qualifications = doctor.qualifications(bengali).trim();
    final subSpecialty = doctor.subSpecialty(bengali);
    final hospital = doctor.hospital(bengali);
    final duration = doctor.consultationDurationMinutes;

    return Scaffold(
      key: const Key('doctor-profile'),
      backgroundColor: DoctorColors.background,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            backgroundColor: DoctorColors.surface,
            foregroundColor: DoctorColors.ink,
            elevation: 0,
            surfaceTintColor: Colors.transparent,
            title: Text(
              context.tr('ডাক্তারের প্রোফাইল', 'Doctor profile'),
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: DoctorColors.ink,
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _Header(
                        doctor: doctor,
                        bengali: bengali,
                        todaySlots: todaySlots,
                      ),
                      const SizedBox(height: 14),
                      if (bio.isNotEmpty) ...[
                        _Block(
                          title: context.tr('ডাক্তার সম্পর্কে', 'About the doctor'),
                          child: Text(
                            bio,
                            style: const TextStyle(
                              fontSize: 12.5,
                              height: 1.6,
                              color: DoctorColors.muted,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      _Block(
                        title: context.tr('যোগ্যতা', 'Qualifications'),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (qualifications.isEmpty)
                              _Muted(
                                context.tr(
                                  'যোগ্যতার তথ্য এখনো যোগ করা হয়নি।',
                                  'Qualifications have not been added yet.',
                                ),
                              )
                            else
                              Text(
                                qualifications,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  height: 1.6,
                                  color: DoctorColors.ink,
                                ),
                              ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                const VerifiedMark(size: 15),
                                const SizedBox(width: 7),
                                Expanded(
                                  child: Text(
                                    context.tr(
                                      'RelaxMet যাচাইকৃত প্রোফাইল',
                                      'Profile verified by RelaxMet',
                                    ),
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: DoctorColors.teal,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      _Block(
                        title: context.tr('অভিজ্ঞতা ও কর্মস্থল', 'Experience'),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              doctor.experienceYears > 0
                                  ? context.tr(
                                      '${doctor.experienceYears} বছরের অভিজ্ঞতা',
                                      '${doctor.experienceYears} years of experience',
                                    )
                                  : context.tr(
                                      'অভিজ্ঞতার বছর যোগ করা হয়নি।',
                                      'Years of experience not added.',
                                    ),
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: DoctorColors.ink,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (hospital.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(
                                hospital,
                                style: const TextStyle(
                                  fontSize: 12,
                                  height: 1.55,
                                  color: DoctorColors.muted,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      _Block(
                        title: context.tr('বিশেষত্ব', 'Specialization'),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            DoctorPill(
                              label: doctor.specialty(bengali),
                              icon: doctorSpecialtyIcon(doctor.specialty(true)),
                              selected: true,
                            ),
                            if (subSpecialty.isNotEmpty)
                              DoctorPill(
                                label: subSpecialty,
                                icon: Icons.workspace_premium_outlined,
                              ),
                            for (final method in doctor.consultationMethods)
                              DoctorPill(
                                label: method == 'online'
                                    ? context.tr('অনলাইন ভিডিও কল', 'Online video call')
                                    : context.tr('চেম্বারে সরাসরি', 'In person'),
                                icon: method == 'online'
                                    ? Icons.videocam_outlined
                                    : Icons.local_hospital_outlined,
                              ),
                          ],
                        ),
                      ),
                      if (doctor.languages.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        _Block(
                          title: context.tr('ভাষা', 'Languages'),
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final language in doctor.languages)
                                DoctorPill(
                                  label: language,
                                  icon: Icons.translate_rounded,
                                ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      _Block(
                        title: context.tr('পরামর্শের তথ্য', 'Consultation details'),
                        child: Column(
                          children: [
                            _DetailRow(
                              label: context.tr('পরামর্শ ফি', 'Consultation fee'),
                              value: doctor.fee,
                            ),
                            if (duration != null)
                              _DetailRow(
                                label: context.tr('সময়কাল', 'Duration'),
                                value: context.tr(
                                  '$duration মিনিট',
                                  '$duration minutes',
                                ),
                              ),
                            _DetailRow(
                              label: context.tr('পদ্ধতি', 'Method'),
                              value: doctor.consultationMethods
                                  .map(
                                    (method) => method == 'online'
                                        ? context.tr('অনলাইন', 'Online')
                                        : context.tr('সরাসরি', 'In person'),
                                  )
                                  .join(' · '),
                            ),
                            _DetailRow(
                              label: context.tr('উপলব্ধ সময়', 'Open times'),
                              value: openSlots.isEmpty
                                  ? context.tr('কোনো সময় ঘোষণা করা হয়নি', 'None published')
                                  : context.tr(
                                      '${openSlots.length}টি সময়',
                                      '${openSlots.length} slots',
                                    ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      _Block(
                        key: const Key('doctor-reviews'),
                        title: context.tr('রোগীর মতামত', 'Patient reviews'),
                        child: _Muted(
                          context.tr(
                            'এখনো কোনো যাচাইকৃত মতামত নেই। পরামর্শ সম্পন্ন হলেই কেবল যাচাইকৃত রোগী মতামত দিতে পারবেন — কোনো নকল রিভিউ দেখানো হয় না।',
                            'No verified reviews yet. Only patients with a completed consultation can review, and no invented review is ever shown.',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 14),
        child: SizedBox(
          height: 50,
          child: FilledButton(
            key: const Key('doctor-profile-book'),
            onPressed: openSlots.isEmpty
                ? null
                : () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          DoctorBookingPage(doctor: doctor, slots: openSlots),
                    ),
                  ),
            style: FilledButton.styleFrom(
              backgroundColor: DoctorColors.teal,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              textStyle: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
              ),
            ),
            child: Text(
              openSlots.isEmpty
                  ? context.tr('এই মুহূর্তে সময় নেই', 'No open time right now')
                  : context.tr('অ্যাপয়েন্টমেন্ট নিন', 'Book appointment'),
            ),
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.doctor,
    required this.bengali,
    required this.todaySlots,
  });

  final RemoteProfessional doctor;
  final bool bengali;
  final List<RemoteAvailabilitySlot> todaySlots;

  @override
  Widget build(BuildContext context) {
    return DoctorCardShell(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DoctorPhoto(
                photoUrl: doctor.photoUrl,
                name: doctor.name(bengali),
                size: 92,
                radius: 24,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            doctor.name(bengali),
                            key: const Key('doctor-profile-name'),
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: DoctorColors.ink,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        const VerifiedMark(size: 17),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      doctor.qualifications(bengali).isEmpty
                          ? doctor.specialty(bengali)
                          : doctor.qualifications(bengali),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: DoctorColors.muted,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        OnlineIndicator(
                          status: doctor.onlineStatus,
                          bengali: bengali,
                          compact: true,
                        ),
                        if (doctor.experienceYears > 0) ...[
                          const SizedBox(width: 8),
                          Text(
                            bengali
                                ? '${doctor.experienceYears}+ বছর'
                                : '${doctor.experienceYears}+ yrs',
                            style: const TextStyle(
                              fontSize: 10.5,
                              color: DoctorColors.muted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              DoctorPill(
                label: doctor.specialty(bengali),
                icon: doctorSpecialtyIcon(doctor.specialty(true)),
                selected: true,
                compact: true,
              ),
              if (doctor.subSpecialty(bengali).isNotEmpty)
                DoctorPill(
                  label: doctor.subSpecialty(bengali),
                  icon: Icons.workspace_premium_outlined,
                  compact: true,
                ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: DoctorColors.surfaceAlt,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr('পরামর্শ ফি', 'Consultation fee'),
                        style: const TextStyle(
                          fontSize: 10.5,
                          color: DoctorColors.muted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 3),
                      DoctorFee(fee: doctor.fee, bengali: bengali),
                    ],
                  ),
                ),
                if (doctor.consultationMethods.contains('online'))
                  DoctorPill(
                    label: context.tr('ভিডিও কল', 'Video call'),
                    icon: Icons.videocam_rounded,
                    color: DoctorColors.teal,
                    background: DoctorColors.tealSoft,
                    compact: true,
                  ),
              ],
            ),
          ),
          if (todaySlots.isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: DoctorNote(
                    text: context.tr(
                      'আজ উপলব্ধ: ${clockTime(todaySlots.first.startAt.toLocal())} – ${clockTime(todaySlots.last.startAt.toLocal())}',
                      'Available today: ${clockTime(todaySlots.first.startAt.toLocal())} – ${clockTime(todaySlots.last.startAt.toLocal())}',
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Block extends StatelessWidget {
  const _Block({super.key, required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DoctorCardShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: DoctorColors.ink,
            ),
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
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

class _Muted extends StatelessWidget {
  const _Muted(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(fontSize: 11.5, height: 1.55, color: DoctorColors.muted),
  );
}
