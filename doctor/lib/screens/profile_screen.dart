import 'package:flutter/material.dart';

import '../l10n/bn_format.dart';
import '../models/appointment.dart';
import '../models/doctor_profile.dart';
import '../services/auth_service.dart';
import '../services/doctor_repository.dart';
import '../theme.dart';
import '../widgets/app_widgets.dart';
import '../widgets/doctor_logo.dart';
import 'settings_screen.dart';

/// Profile tab: how the doctor appears, verification state, editable
/// professional details and the public preview patients see.
class MyProfileScreen extends StatelessWidget {
  const MyProfileScreen({
    super.key,
    required this.profile,
    required this.repository,
  });

  final DoctorProfile profile;
  final DoctorRepository repository;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<DoctorAppointment>>(
      stream: repository.watchAppointments(profile.userId),
      builder: (context, snapshot) {
        final appointments = snapshot.data ?? const <DoctorAppointment>[];
        final completed = appointments.where((item) => item.isCompleted).length;
        final patients = appointments
            .where((item) => !item.isCancelled)
            .map((item) => item.patientUserId)
            .toSet()
            .length;
        return ListView(
          padding: EdgeInsets.zero,
          children: [
            GradientHeader(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 26),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Text(
                        'প্রোফাইল',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => SettingsScreen(
                              profile: profile,
                              repository: repository,
                            ),
                          ),
                        ),
                        icon: const Icon(
                          Icons.settings_outlined,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  InitialsAvatar(
                    name: profile.nameBn,
                    size: 72,
                    background: Colors.white.withValues(alpha: 0.14),
                    foreground: DoctorPalette.mintBright,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    profile.nameBn,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    profile.specialtyBn.isEmpty
                        ? 'বিশেষত্ব যোগ করুন'
                        : profile.specialtyBn,
                    style: const TextStyle(
                      color: Color(0xFFBCD2E2),
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TagPill(
                    label: DoctorProfile.verificationLabelBn(
                      profile.verificationStatus,
                    ),
                    tone: profile.isVerified
                        ? PillTone.success
                        : profile.isRejected
                        ? PillTone.danger
                        : PillTone.pending,
                    icon: profile.isVerified
                        ? Icons.verified_rounded
                        : Icons.hourglass_top_rounded,
                  ),
                ],
              ),
            ),
            PageBody(
              maxWidth: 640,
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 26),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _MiniStat(
                          label: 'রোগী',
                          value: bnDigits(patients),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _MiniStat(
                          label: 'সম্পন্ন',
                          value: bnDigits(completed),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _MiniStat(
                          label: 'অভিজ্ঞতা',
                          value: '${bnDigits(profile.experienceYears)} বছর',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  const SectionHeading(title: 'পেশাগত তথ্য'),
                  AppCard(
                    child: Column(
                      children: [
                        InfoRow(
                          icon: Icons.workspace_premium_outlined,
                          label: 'যোগ্যতা',
                          value: profile.qualificationsBn,
                        ),
                        const Divider(),
                        InfoRow(
                          icon: Icons.local_hospital_outlined,
                          label: 'হাসপাতাল / চেম্বার',
                          value: profile.hospitalBn,
                        ),
                        const Divider(),
                        InfoRow(
                          icon: Icons.payments_outlined,
                          label: 'কনসালটেশন ফি',
                          value: profile.consultationFeeCents == 0
                              ? 'নির্ধারিত হয়নি'
                              : formatTaka(profile.consultationFeeCents),
                        ),
                        const Divider(),
                        InfoRow(
                          icon: Icons.translate_rounded,
                          label: 'পরামর্শের ভাষা',
                          value: profile.languages.join(', '),
                        ),
                        const Divider(),
                        InfoRow(
                          icon: profile.consultationMethods.contains('online')
                              ? Icons.videocam_outlined
                              : Icons.local_hospital_outlined,
                          label: 'কনসালটেশনের ধরন',
                          value: profile.consultationMethods
                              .map(
                                (method) => method == 'online'
                                    ? 'অনলাইন'
                                    : 'সরাসরি',
                              )
                              .join(' • '),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  const SectionHeading(title: 'পরিচিতি'),
                  AppCard(
                    child: Text(
                      profile.bioBn.isEmpty
                          ? 'এখনো পরিচিতি লেখা হয়নি। সংক্ষিপ্ত পরিচিতি যোগ করলে রোগীরা '
                                'আপনাকে আরও ভালোভাবে জানতে পারেন।'
                          : profile.bioBn,
                      style: DoctorText.body.copyWith(
                        fontSize: 12.5,
                        color: profile.bioBn.isEmpty
                            ? DoctorPalette.muted
                            : DoctorPalette.ink,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  PrimaryButton(
                    label: 'প্রোফাইল সম্পাদনা করুন',
                    icon: Icons.edit_outlined,
                    onPressed: () => showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      builder: (_) => _EditProfileSheet(
                        profile: profile,
                        repository: repository,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SoftButton(
                    label: 'রোগীদের যা দেখা যায়',
                    icon: Icons.visibility_outlined,
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => PublicDoctorProfileScreen(
                          profile: profile,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Center(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const DoctorLogoMark(size: 16),
                        const SizedBox(width: 6),
                        Text(
                          'RelaxMet Doctor • '
                          '${profile.isPublic ? 'প্রোফাইল প্রকাশিত' : 'প্রকাশের অপেক্ষায়'}',
                          style: const TextStyle(
                            fontSize: 10,
                            color: DoctorPalette.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: DoctorPalette.navy,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(fontSize: 10.5, color: DoctorPalette.muted),
          ),
        ],
      ),
    );
  }
}

class _EditProfileSheet extends StatefulWidget {
  const _EditProfileSheet({required this.profile, required this.repository});

  final DoctorProfile profile;
  final DoctorRepository repository;

  @override
  State<_EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends State<_EditProfileSheet> {
  late final _nameBn = TextEditingController(text: widget.profile.nameBn);
  late final _specialty = TextEditingController(
    text: widget.profile.specialtyBn,
  );
  late final _subSpecialty = TextEditingController(
    text: widget.profile.subSpecialtyBn,
  );
  late final _qualifications = TextEditingController(
    text: widget.profile.qualificationsBn,
  );
  late final _hospital = TextEditingController(text: widget.profile.hospitalBn);
  late final _experience = TextEditingController(
    text: widget.profile.experienceYears.toString(),
  );
  late final _fee = TextEditingController(
    text: (widget.profile.consultationFeeCents ~/ 100).toString(),
  );
  late final _bio = TextEditingController(text: widget.profile.bioBn);
  late final _language = TextEditingController(
    text: widget.profile.languages.join(', '),
  );
  bool _online = true;
  bool _inPerson = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _online = widget.profile.consultationMethods.contains('online');
    _inPerson = widget.profile.consultationMethods.contains('inPerson');
  }

  @override
  void dispose() {
    for (final controller in [
      _nameBn,
      _specialty,
      _subSpecialty,
      _qualifications,
      _hospital,
      _experience,
      _fee,
      _bio,
      _language,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_nameBn.text.trim().length < 3 || _specialty.text.trim().isEmpty) {
      setState(() => _error = 'নাম ও বিশেষত্ব অবশ্যই দিতে হবে।');
      return;
    }
    final fee = int.tryParse(_fee.text.trim()) ?? 0;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final methods = <String>[
        if (_online) 'online',
        if (_inPerson) 'inPerson',
      ];
      await widget.repository.saveProfile(
        widget.profile.copyWith(
          nameBn: _nameBn.text.trim(),
          specialtyBn: _specialty.text.trim(),
          subSpecialtyBn: _subSpecialty.text.trim(),
          qualificationsBn: _qualifications.text.trim(),
          hospitalBn: _hospital.text.trim(),
          experienceYears: int.tryParse(_experience.text.trim()) ?? 0,
          consultationFeeCents: fee * 100,
          bioBn: _bio.text.trim(),
          languages: _language.text
              .split(',')
              .map((item) => item.trim())
              .where((item) => item.isNotEmpty)
              .toList(),
          consultationMethods: methods.isEmpty ? const ['online'] : methods,
        ),
      );
      if (!mounted) return;
      showAppSnack(context, 'প্রোফাইল আপডেট হয়েছে');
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
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.9,
        maxChildSize: 0.95,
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
              'প্রোফাইল সম্পাদনা',
              style: DoctorText.title.copyWith(fontSize: 18),
            ),
            const SizedBox(height: 14),
            _field('নাম', _nameBn),
            _field('বিশেষত্ব', _specialty),
            _field('সাব-স্পেশালিটি', _subSpecialty, optional: true),
            _field('যোগ্যতা', _qualifications, optional: true),
            _field('হাসপাতাল / চেম্বার', _hospital, optional: true),
            Row(
              children: [
                Expanded(child: _field('অভিজ্ঞতা (বছর)', _experience)),
                const SizedBox(width: 10),
                Expanded(child: _field('ফি (টাকা)', _fee)),
              ],
            ),
            _field('পরিচিতি', _bio, maxLines: 4),
            _field('ভাষা (কমা দিয়ে)', _language),
            const SizedBox(height: 4),
            const Text(
              'কনসালটেশনের ধরন',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: DoctorPalette.ink,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: [
                FilterChip(
                  label: const Text('অনলাইন ভিডিও'),
                  selected: _online,
                  onSelected: (value) => setState(() => _online = value),
                ),
                FilterChip(
                  label: const Text('চেম্বারে সরাসরি'),
                  selected: _inPerson,
                  onSelected: (value) => setState(() => _inPerson = value),
                ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: const TextStyle(
                  color: DoctorPalette.danger,
                  fontSize: 11.5,
                ),
              ),
            ],
            const SizedBox(height: 16),
            PrimaryButton(
              label: 'সংরক্ষণ করুন',
              icon: Icons.save_outlined,
              loading: _saving,
              onPressed: _saving ? null : _save,
            ),
          ],
        ),
      ),
    );
  }

  Widget _field(
    String label,
    TextEditingController controller, {
    bool optional = false,
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            optional ? '$label (ঐচ্ছিক)' : label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: DoctorPalette.ink,
            ),
          ),
          const SizedBox(height: 5),
          TextField(
            controller: controller,
            maxLines: maxLines,
            decoration: const InputDecoration(isDense: true),
          ),
        ],
      ),
    );
  }
}

/// The exact card patients see in the RelaxMet directory.
class PublicDoctorProfileScreen extends StatelessWidget {
  const PublicDoctorProfileScreen({super.key, required this.profile});

  final DoctorProfile profile;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('পাবলিক প্রোফাইল')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: DoctorPalette.brandGradient,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              children: [
                InitialsAvatar(
                  name: profile.nameBn,
                  size: 64,
                  background: Colors.white.withValues(alpha: 0.14),
                  foreground: DoctorPalette.mintBright,
                ),
                const SizedBox(height: 12),
                Text(
                  profile.nameBn,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  profile.specialtyBn,
                  style: const TextStyle(
                    color: Color(0xFFBCD2E2),
                    fontSize: 11.5,
                  ),
                ),
                const SizedBox(height: 8),
                TagPill(
                  label: profile.isVerified ? 'যাচাইকৃত ডাক্তার' : 'যাচাই চলছে',
                  tone: profile.isVerified ? PillTone.success : PillTone.pending,
                  icon: Icons.verified_outlined,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          AppCard(
            child: Column(
              children: [
                InfoRow(
                  icon: Icons.workspace_premium_outlined,
                  label: 'যোগ্যতা',
                  value: profile.qualificationsBn,
                ),
                const Divider(),
                InfoRow(
                  icon: Icons.local_hospital_outlined,
                  label: 'হাসপাতাল',
                  value: profile.hospitalBn,
                ),
                const Divider(),
                InfoRow(
                  icon: Icons.timelapse_outlined,
                  label: 'অভিজ্ঞতা',
                  value: '${bnDigits(profile.experienceYears)} বছর',
                ),
                const Divider(),
                InfoRow(
                  icon: Icons.payments_outlined,
                  label: 'ফি',
                  value: formatTaka(profile.consultationFeeCents),
                ),
              ],
            ),
          ),
          if (profile.bioBn.isNotEmpty) ...[
            const SizedBox(height: 16),
            const SectionHeading(title: 'পরিচিতি'),
            AppCard(
              child: Text(
                profile.bioBn,
                style: DoctorText.body.copyWith(fontSize: 12.5),
              ),
            ),
          ],
          const SizedBox(height: 16),
          SoftButton(
            label: 'বুকিং রোগী অ্যাপ থেকে হয়',
            icon: Icons.info_outline,
            onPressed: () => showAppSnack(
              context,
              'রোগীরা RelaxMet অ্যাপ থেকে আপনার খোলা স্লট বুক করতে পারেন।',
            ),
          ),
        ],
      ),
    );
  }
}
