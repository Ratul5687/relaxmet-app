import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../data/app_state.dart';
import '../data/remote_content.dart';
import '../data/remote_content_controller.dart';
import '../widgets/app_ui.dart';
import '../widgets/remote_content_status.dart';

class DoctorsScreen extends StatelessWidget {
  const DoctorsScreen({super.key});

  static const _specialties = [
    ('মানসিক রোগ বিশেষজ্ঞ', 'Psychiatry'),
    ('ক্লিনিক্যাল সাইকোলজি', 'Clinical psychology'),
    ('কাউন্সেলিং সাইকোলজি', 'Counselling psychology'),
    ('শিশু ও কিশোর মনোরোগ', 'Child & adolescent mental health'),
  ];

  static const _verificationSteps = [
    (
      'পেশাগত লাইসেন্স যাচাই',
      'Professional licence check',
      'বাংলাদেশ মেডিকেল ও ডেন্টাল কাউন্সিলের নিবন্ধন যাচাই করা হবে।',
      'Registration will be checked with the Bangladesh Medical and Dental Council.',
    ),
    (
      'পরিচয় ও যোগাযোগ যাচাই',
      'Identity and contact check',
      'নিবন্ধিত ইমেইল ও ফোনে সরাসরি যোগাযোগ করে পরিচয় নিশ্চিত করা হবে।',
      'Identity will be confirmed directly through registered email and phone.',
    ),
    (
      'সম্মতি ও প্রোফাইল অনুমোদন',
      'Consent and profile approval',
      'চিকিৎসকের লিখিত সম্মতি ছাড়া কোনো প্রোফাইল প্রকাশ করা হবে না।',
      'No profile will be published without the doctor\'s written consent.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final bengali = Localizations.localeOf(context).languageCode == 'bn';
    final remote = remoteContentOrNull(context);
    final doctors =
        remote?.content.professionals ?? const <RemoteProfessional>[];
    final slots =
        remote?.content.availabilitySlots ?? const <RemoteAvailabilitySlot>[];
    return Scaffold(
      key: const Key('doctors-screen'),
      appBar: AppBar(title: Text(context.tr('চিকিৎসক তালিকা', 'Doctors'))),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              const RemoteContentStatus(),
              GlassPanel(
                padding: const EdgeInsets.all(24),
                radius: 28,
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFF111D43),
                    Color(0xFF293675),
                    Color(0xFF51457F),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(15),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.14),
                            ),
                          ),
                          child: const Icon(
                            Icons.verified_user_outlined,
                            color: AppColors.cyan,
                            size: 23,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: StatusPill(
                              label: context.tr(
                                'শুধু যাচাইকৃত প্রোফাইল',
                                'Verified profiles only',
                              ),
                              icon: Icons.shield_outlined,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    Text(
                      context.tr(
                        'তালিকা খালি থাকুক, নকল প্রোফাইল নয়।',
                        'An empty list is better than a fake one.',
                      ),
                      key: const Key('doctors-principle'),
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(
                            color: Colors.white,
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            height: 1.25,
                          ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      context.tr(
                        'প্রতিটি চিকিৎসকের নিবন্ধন, পরিচয় ও সম্মতি যাচাই না হওয়া পর্যন্ত তালিকায় কাউকে দেখানো হবে না।',
                        'No doctor appears here until registration, identity, and consent have been checked.',
                      ),
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12.5,
                        height: 1.55,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              if (doctors.isEmpty)
                _EmptyDoctors(remote: remote)
              else
                for (final doctor in doctors)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: _DoctorCard(
                      key: Key('doctor-card-${doctor.id}'),
                      doctor: doctor,
                      slots: slots
                          .where((slot) => slot.doctorId == doctor.id)
                          .toList(),
                      bengali: bengali,
                      remote: remote,
                    ),
                  ),
              const SizedBox(height: 24),
              SectionHeading(
                title: context.tr(
                  'যে বিশেষত্বগুলো যুক্ত হবে',
                  'Planned specialties',
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 9,
                runSpacing: 9,
                children: [
                  for (final specialty in _specialties)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.navySoft.withValues(alpha: 0.88),
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(
                          color: AppColors.lavender.withValues(alpha: 0.2),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: const BoxDecoration(
                              color: AppColors.lavender,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            bengali ? specialty.$1 : specialty.$2,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 24),
              GlassPanel(
                padding: const EdgeInsets.all(21),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: AppColors.cyan.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: const Icon(
                            Icons.fact_check_outlined,
                            size: 21,
                            color: AppColors.cyan,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            context.tr(
                              'যাচাই প্রক্রিয়া',
                              'Verification process',
                            ),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    for (
                      var index = 0;
                      index < _verificationSteps.length;
                      index++
                    ) ...[
                      _StepRow(
                        number: index + 1,
                        title: bengali
                            ? _verificationSteps[index].$1
                            : _verificationSteps[index].$2,
                        body: bengali
                            ? _verificationSteps[index].$3
                            : _verificationSteps[index].$4,
                      ),
                      if (index != _verificationSteps.length - 1)
                        Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: Container(
                            width: 1,
                            height: 20,
                            color: AppColors.line,
                          ),
                        ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              GlassPanel(
                padding: const EdgeInsets.all(16),
                radius: 18,
                color: AppColors.coral.withValues(alpha: 0.045),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.emergency_outlined,
                      size: 19,
                      color: AppColors.coral,
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Text(
                        context.tr(
                          'জরুরি অবস্থায় ৯৯৯-এ কল করুন। এই তালিকা কখনো জরুরি সেবার বিকল্প নয়।',
                          'In an emergency call 999. This directory is never a substitute for emergency care.',
                        ),
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(height: 1.5),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyDoctors extends StatelessWidget {
  const _EmptyDoctors({required this.remote});

  final RemoteContentController? remote;

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      key: const Key('doctors-empty'),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 26),
      child: Column(
        children: [
          Container(
            width: 82,
            height: 82,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  AppColors.cyan.withValues(alpha: 0.18),
                  AppColors.lavender.withValues(alpha: 0.14),
                ],
              ),
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: AppColors.cyan.withValues(alpha: 0.22)),
            ),
            child: const Icon(
              Icons.medical_services_outlined,
              size: 35,
              color: AppColors.cyan,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            context.tr(
              'এখনো কোনো যাচাইকৃত চিকিৎসক নেই',
              'No verified doctors yet',
            ),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontSize: 19),
          ),
          const SizedBox(height: 8),
          Text(
            context.tr(
              'এই মুহূর্তে অ্যাপয়েন্টমেন্ট নেওয়া সম্ভব নয়। কোনো কাল্পনিক নাম, ছবি বা ফি দেখানো হচ্ছে না।',
              'Appointments cannot be booked right now. No invented names, photos, or fees are shown.',
            ),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(fontSize: 12.5, height: 1.55),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: const Key('doctors-book'),
              onPressed: null,
              child: Text(
                context.tr(
                  'অ্যাপয়েন্টমেন্ট শীঘ্রই',
                  'Appointments coming soon',
                ),
              ),
            ),
          ),
          if (remote?.enabled == true) ...[
            const SizedBox(height: 10),
            Text(
              context.tr(
                'বুকিংয়ের জন্য Firebase সাইন-ইন ও ব্যাকএন্ড নিশ্চিতকরণ প্রয়োজন।',
                'Booking requires Firebase sign-in and backend confirmation.',
              ),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}

class _DoctorCard extends StatefulWidget {
  const _DoctorCard({
    super.key,
    required this.doctor,
    required this.slots,
    required this.bengali,
    required this.remote,
  });

  final RemoteProfessional doctor;
  final List<RemoteAvailabilitySlot> slots;
  final bool bengali;
  final RemoteContentController? remote;

  @override
  State<_DoctorCard> createState() => _DoctorCardState();
}

class _DoctorCardState extends State<_DoctorCard> {
  late final TextEditingController _note;
  late final TextEditingController _contact;
  String? _selectedSlotId;
  bool _submitting = false;
  bool _requestSent = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _note = TextEditingController();
    _contact = TextEditingController();
    _selectedSlotId = widget.slots.isEmpty ? null : widget.slots.first.id;
  }

  @override
  void didUpdateWidget(covariant _DoctorCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_selectedSlotId == null ||
        widget.slots.every((slot) => slot.id != _selectedSlotId)) {
      _selectedSlotId = widget.slots.isEmpty ? null : widget.slots.first.id;
    }
  }

  @override
  void dispose() {
    _note.dispose();
    _contact.dispose();
    super.dispose();
  }

  RemoteAvailabilitySlot? get _selectedSlot {
    for (final slot in widget.slots) {
      if (slot.id == _selectedSlotId) return slot;
    }
    return null;
  }

  Future<void> _openVideo(BuildContext context) async {
    final url = widget.doctor.videoUrl;
    if (url == null) return;
    var opened = false;
    try {
      opened = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      opened = false;
    }
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.trRead(
              'ভিডিওটি খোলা যায়নি।',
              'The video could not be opened.',
            ),
          ),
        ),
      );
    }
  }

  Future<void> _submit() async {
    final slot = _selectedSlot;
    final remote = widget.remote;
    final doctor = widget.doctor;
    if (_submitting || _requestSent || slot == null || remote == null) return;
    if (!doctor.canBeBooked) {
      setState(() => _error = StateError('doctor-account-missing'));
      return;
    }
    final contact = _contact.text.trim();
    if (contact.isEmpty) {
      setState(() => _error = StateError('contact-required'));
      return;
    }
    final state = context.read<AppState>();
    final request = RemoteAppointmentRequest(
      doctorId: doctor.id,
      doctorUserId: doctor.userId,
      slotId: slot.id,
      scheduledAt: slot.startAt,
      feeCents: doctor.consultationFeeCents,
      currency: doctor.currency,
      consultationMethod: doctor.consultationMethod(),
      patientContact: contact,
      patientName: state.isGuest ? null : state.displayName,
      patientNote: _note.text,
    );
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await remote.requestAppointment(request);
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _requestSent = true;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final doctor = widget.doctor;
    final slots = widget.slots;
    final bengali = widget.bengali;
    final remote = widget.remote;
    final photoUrl = doctor.photoUrl;
    return GlassPanel(
      key: Key('doctor-${doctor.id}'),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: SizedBox(
                  width: 68,
                  height: 68,
                  child: photoUrl == null
                      ? const ColoredBox(
                          color: AppColors.navySoft,
                          child: Icon(
                            Icons.person_outline_rounded,
                            color: AppColors.cyan,
                            size: 32,
                          ),
                        )
                      : Image.network(
                          photoUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const ColoredBox(
                            color: AppColors.navySoft,
                            child: Icon(
                              Icons.person_outline_rounded,
                              color: AppColors.cyan,
                              size: 32,
                            ),
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      doctor.name(bengali),
                      style: Theme.of(context).textTheme.titleLarge
                          ?.copyWith(fontSize: 19),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      doctor.specialty(bengali),
                      style: const TextStyle(
                        color: AppColors.cyan,
                        fontSize: 12.5,
                      ),
                    ),
                    if (doctor.qualifications(bengali).isNotEmpty) ...[
                      const SizedBox(height: 5),
                      Text(
                        doctor.qualifications(bengali),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
              const Icon(
                Icons.verified_rounded,
                color: AppColors.cyan,
                size: 21,
              ),
            ],
          ),
          if (doctor.bio(bengali).isNotEmpty) ...[
            const SizedBox(height: 13),
            Text(
              doctor.bio(bengali),
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(fontSize: 12.5),
            ),
          ],
          const SizedBox(height: 13),
          Text(
            context.tr(
              'পরামর্শ ফি: ${formatMinorUnits(doctor.consultationFeeCents, doctor.currency)}',
              'Consultation fee: ${formatMinorUnits(doctor.consultationFeeCents, doctor.currency)}',
            ),
            style: const TextStyle(
              color: AppColors.ink,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 13),
          Text(
            context.tr('লাইভ উপলব্ধতা', 'Live availability'),
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontSize: 13.5),
          ),
          const SizedBox(height: 7),
          if (slots.isEmpty)
            Text(
              context.tr(
                'এই মুহূর্তে উপলব্ধ সময় নেই।',
                'No current availability.',
              ),
              style: Theme.of(context).textTheme.bodySmall,
            )
          else
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                for (final slot in slots)
                  ChoiceChip(
                    key: Key('doctor-slot-${doctor.id}-${slot.id}'),
                    selected: slot.id == _selectedSlotId,
                    onSelected: _submitting || _requestSent
                        ? null
                        : (selected) {
                            if (!selected) return;
                            setState(() {
                              _selectedSlotId = slot.id;
                              _error = null;
                            });
                          },
                    avatar: const Icon(Icons.schedule_rounded, size: 15),
                    label: Text(
                      '${shortDate(slot.startAt.toLocal(), bengali)} · ${clockTime(slot.startAt.toLocal())}',
                    ),
                  ),
              ],
            ),
          if (slots.isNotEmpty) ...[
            const SizedBox(height: 12),
            TextField(
              key: Key('doctor-contact-${doctor.id}'),
              controller: _contact,
              enabled: !_submitting && !_requestSent,
              keyboardType: TextInputType.phone,
              maxLength: 160,
              decoration: InputDecoration(
                labelText: context.tr(
                  'মোবাইল নম্বর',
                  'Mobile number',
                ),
                helperText: context.tr(
                  'এই নম্বরে পেমেন্ট ও সময়ের তথ্য জানানো হবে।',
                  'Payment and time details are shared on this number.',
                ),
              ),
            ),
            TextField(
              key: Key('doctor-note-${doctor.id}'),
              controller: _note,
              enabled: !_submitting && !_requestSent,
              minLines: 1,
              maxLines: 3,
              maxLength: 1000,
              decoration: InputDecoration(
                labelText: context.tr(
                  'চিকিৎসকের জন্য নোট (ঐচ্ছিক)',
                  'Note for the doctor (optional)',
                ),
              ),
            ),
          ],
          if (doctor.videoUrl != null) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              key: Key('doctor-video-${doctor.id}'),
              onPressed: () => _openVideo(context),
              icon: const Icon(Icons.play_circle_outline_rounded),
              label: Text(context.tr('পরিচিতি ভিডিও', 'Introduction video')),
            ),
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: Key('doctor-book-${doctor.id}'),
              onPressed:
                  remote == null ||
                      _selectedSlot == null ||
                      _submitting ||
                      _requestSent
                  ? null
                  : _submit,
              child: _submitting
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          key: Key('doctor-request-progress-${doctor.id}'),
                          width: 16,
                          height: 16,
                          child: const CircularProgressIndicator(
                            strokeWidth: 2,
                          ),
                        ),
                        const SizedBox(width: 9),
                        Text(
                          context.tr(
                            'অনুরোধ পাঠানো হচ্ছে…',
                            'Sending request…',
                          ),
                        ),
                      ],
                    )
                  : Text(
                      _requestSent
                          ? context.tr('অনুরোধ অপেক্ষমাণ', 'Request pending')
                          : slots.isEmpty
                          ? context.tr(
                              'কোনো সময় উপলব্ধ নেই',
                              'No slot available',
                            )
                          : context.tr(
                              'এই সময়ের জন্য অনুরোধ করুন',
                              'Request this slot',
                            ),
                    ),
            ),
          ),
          if (_error case final error?) ...[
            const SizedBox(height: 9),
            Text(
              switch (error) {
                AnonymousAuthDisabledException() => context.tr(
                  'অ্যানোনিমাস সাইন-ইন বন্ধ আছে, তাই অনুরোধ পাঠানো হয়নি। Firebase-এ Anonymous Authentication চালু করুন।',
                  'Anonymous sign-in is disabled, so the request was not sent. Enable Anonymous Authentication in Firebase.',
                ),
                StateError(message: 'contact-required') => context.tr(
                  'মোবাইল নম্বর দিয়ে আবার চেষ্টা করুন।',
                  'Enter your mobile number and try again.',
                ),
                StateError(message: 'doctor-account-missing') => context.tr(
                  'এই ডাক্তারের অ্যাকাউন্ট এখনো সংযুক্ত নয়, তাই বুকিং নেওয়া যাচ্ছে না।',
                  'This doctor has no linked account yet, so booking is not possible.',
                ),
                StateError(message: 'slot-taken') => context.tr(
                  'এই সময়টি এইমাত্র অন্য একজন নিয়ে নিয়েছেন। অন্য সময় বেছে নিন।',
                  'That time was just taken. Please choose another slot.',
                ),
                StateError(message: 'slot-inactive') ||
                StateError(message: 'slot-missing') => context.tr(
                  'এই সময়টি আর উপলব্ধ নেই। তালিকা রিফ্রেশ করুন।',
                  'That slot is no longer available. Refresh the list.',
                ),
                _ => context.tr(
                  'অনুরোধ পাঠানো যায়নি। সংযোগ পরীক্ষা করে আবার চেষ্টা করুন।',
                  'The request could not be sent. Check your connection and try again.',
                ),
              },
              key: Key('doctor-request-error-${doctor.id}'),
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: AppColors.coral),
            ),
          ],
          if (_requestSent) ...[
            const SizedBox(height: 9),
            Text(
              context.tr(
                'অনুরোধ পাঠানো হয়েছে: PAYMENT_PENDING। সময়টি ১৫ মিনিটের জন্য সাময়িকভাবে সংরক্ষিত। পেমেন্ট যাচাই করে অ্যাডমিন অনুমোদন দিলে বুকিং নিশ্চিত হবে এবং নোটিফিকেশন পাবেন।',
                'Request sent as PAYMENT_PENDING. The slot is held for 15 minutes. An admin verifies the payment and approves the booking; only then is it confirmed and you are notified.',
              ),
              key: Key('doctor-request-success-${doctor.id}'),
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: AppColors.cyan),
            ),
          ],
          const SizedBox(height: 7),
          Text(
            context.tr(
              'অনুরোধের সাথে সময়টি সাময়িকভাবে সংরক্ষিত হয়, তাই একই সময়ে দুইজন বুক করতে পারেন না। পেমেন্ট যাচাই ও অ্যাডমিন অনুমোদনের আগে এটি নিশ্চিত বুকিং নয়।',
              'A request holds the slot atomically, so two patients cannot book the same time. It is not a confirmed booking until the payment is verified and an admin approves it.',
            ),
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(fontSize: 10.5),
          ),
        ],
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.number,
    required this.title,
    required this.body,
  });

  final int number;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 29,
          height: 29,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [AppColors.cyan, AppColors.lavender],
            ),
            shape: BoxShape.circle,
          ),
          child: Text(
            '$number',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w900,
              color: AppColors.midnight,
            ),
          ),
        ),
        const SizedBox(width: 13),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                body,
                style: const TextStyle(
                  fontSize: 12,
                  height: 1.5,
                  color: AppColors.muted,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
