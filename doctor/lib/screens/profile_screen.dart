import 'package:flutter/material.dart';

import '../models/doctor_profile.dart';
import '../services/auth_service.dart';
import '../services/doctor_repository.dart';
import '../theme.dart';
import '../widgets/doctor_logo.dart';
import '../widgets/section_card.dart';

/// Full-page profile editor used from the pending/rejected status screen.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({
    super.key,
    required this.profile,
    required this.repository,
  });

  final DoctorProfile profile;
  final DoctorRepository repository;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('প্রোফাইল')),
      body: SafeArea(
        child: ProfileEditor(profile: profile, repository: repository),
      ),
    );
  }
}

/// Editable profile form. Only the fields a doctor may change are written;
/// verification fields stay under admin control in the security rules.
class ProfileEditor extends StatefulWidget {
  const ProfileEditor({
    super.key,
    required this.profile,
    required this.repository,
  });

  final DoctorProfile profile;
  final DoctorRepository repository;

  @override
  State<ProfileEditor> createState() => _ProfileEditorState();
}

class _ProfileEditorState extends State<ProfileEditor> {
  late final TextEditingController _nameBn;
  late final TextEditingController _nameEn;
  late final TextEditingController _specialtyBn;
  late final TextEditingController _specialtyEn;
  late final TextEditingController _subSpecialtyBn;
  late final TextEditingController _qualifications;
  late final TextEditingController _hospitalBn;
  late final TextEditingController _experience;
  late final TextEditingController _feeTaka;
  late final TextEditingController _bioBn;

  late Set<String> _methods;
  late Set<String> _languages;
  late int _duration;
  late String _status;

  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final profile = widget.profile;
    _nameBn = TextEditingController(text: profile.nameBn);
    _nameEn = TextEditingController(text: profile.nameEn);
    _specialtyBn = TextEditingController(text: profile.specialtyBn);
    _specialtyEn = TextEditingController(text: profile.specialtyEn);
    _subSpecialtyBn = TextEditingController(text: profile.subSpecialtyBn);
    _qualifications = TextEditingController(text: profile.qualificationsBn);
    _hospitalBn = TextEditingController(text: profile.hospitalBn);
    _experience = TextEditingController(text: '${profile.experienceYears}');
    _feeTaka = TextEditingController(text: '${profile.consultationFeeTaka}');
    _bioBn = TextEditingController(text: profile.bioBn);
    _methods = profile.consultationMethods.toSet();
    _languages = profile.languages.toSet();
    _duration = profile.consultationDurationMinutes;
    _status = profile.onlineStatus;
  }

  @override
  void dispose() {
    for (final controller in [
      _nameBn,
      _nameEn,
      _specialtyBn,
      _specialtyEn,
      _subSpecialtyBn,
      _qualifications,
      _hospitalBn,
      _experience,
      _feeTaka,
      _bioBn,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final nameBn = _nameBn.text.trim();
    final specialtyBn = _specialtyBn.text.trim();
    final fee = int.tryParse(_feeTaka.text.trim());
    final experience = int.tryParse(_experience.text.trim()) ?? 0;

    if (nameBn.isEmpty || specialtyBn.isEmpty) {
      setState(() => _error = 'নাম ও বিশেষত্ব পূরণ করা আবশ্যক।');
      return;
    }
    if (fee == null || fee < 0 || fee > 1000000) {
      setState(() => _error = 'কনসালটেশন ফি সঠিকভাবে লিখুন (টাকায়)।');
      return;
    }
    if (experience < 0 || experience > 80) {
      setState(() => _error = 'অভিজ্ঞতা ০ থেকে ৮০ বছরের মধ্যে লিখুন।');
      return;
    }
    if (_methods.isEmpty) {
      setState(() => _error = 'কমপক্ষে একটি কনসালটেশন মাধ্যম নির্বাচন করুন।');
      return;
    }

    final updated = widget.profile.copyWith(
      nameBn: nameBn,
      nameEn: _nameEn.text.trim(),
      specialtyBn: specialtyBn,
      specialtyEn: _specialtyEn.text.trim(),
      subSpecialtyBn: _subSpecialtyBn.text.trim(),
      qualificationsBn: _qualifications.text.trim(),
      hospitalBn: _hospitalBn.text.trim(),
      experienceYears: experience,
      consultationFeeCents: fee * 100,
      consultationMethods: _methods.toList(),
      languages: _languages.toList(),
      bioBn: _bioBn.text.trim(),
      consultationDurationMinutes: _duration,
      onlineStatus: _status,
    );

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.repository.saveProfile(updated);
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('প্রোফাইল সংরক্ষণ হয়েছে।')));
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = dataErrorMessage(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            SectionCard(
              child: Row(
                children: [
                  const DoctorLogoMark(size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.profile.nameBn,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: DoctorPalette.ink,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          widget.profile.specialtyBn,
                          style: const TextStyle(
                            fontSize: 13,
                            color: DoctorPalette.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  StatusPill(
                    label: DoctorProfile.verificationLabelBn(
                      widget.profile.verificationStatus,
                    ),
                    color: widget.profile.isVerified
                        ? DoctorPalette.teal
                        : DoctorPalette.warning,
                    icon: widget.profile.isVerified
                        ? Icons.verified_outlined
                        : Icons.hourglass_top,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            SectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'পরিচিতি',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: DoctorPalette.ink,
                    ),
                  ),
                  const SizedBox(height: 14),
                  const FieldLabel('ডাক্তারের নাম'),
                  TextField(
                    controller: _nameBn,
                    enabled: !_busy,
                    decoration: const InputDecoration(),
                  ),
                  const SizedBox(height: 14),
                  const FieldLabel('Name in English', optional: true),
                  TextField(
                    controller: _nameEn,
                    enabled: !_busy,
                    decoration: const InputDecoration(),
                  ),
                  const SizedBox(height: 14),
                  const FieldLabel('বিশেষত্ব'),
                  TextField(
                    controller: _specialtyBn,
                    enabled: !_busy,
                    decoration: const InputDecoration(),
                  ),
                  const SizedBox(height: 14),
                  const FieldLabel('Specialty in English', optional: true),
                  TextField(
                    controller: _specialtyEn,
                    enabled: !_busy,
                    decoration: const InputDecoration(),
                  ),
                  const SizedBox(height: 14),
                  const FieldLabel('উপ-বিশেষত্ব', optional: true),
                  TextField(
                    controller: _subSpecialtyBn,
                    enabled: !_busy,
                    decoration: const InputDecoration(),
                  ),
                  const SizedBox(height: 14),
                  const FieldLabel('শিক্ষাগত যোগ্যতা', optional: true),
                  TextField(
                    controller: _qualifications,
                    enabled: !_busy,
                    maxLines: 2,
                    decoration: const InputDecoration(),
                  ),
                  const SizedBox(height: 14),
                  const FieldLabel('কর্মস্থল / হাসপাতাল', optional: true),
                  TextField(
                    controller: _hospitalBn,
                    enabled: !_busy,
                    decoration: const InputDecoration(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            SectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'চেম্বার ও পরামর্শ',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: DoctorPalette.ink,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const FieldLabel('অভিজ্ঞতা (বছর)'),
                            TextField(
                              controller: _experience,
                              enabled: !_busy,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const FieldLabel('ফি (টাকা)'),
                            TextField(
                              controller: _feeTaka,
                              enabled: !_busy,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const FieldLabel('কনসালটেশন মাধ্যম'),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      FilterChip(
                        label: const Text('অনলাইন'),
                        selected: _methods.contains('online'),
                        onSelected: _busy
                            ? null
                            : (selected) => setState(() {
                                if (selected) {
                                  _methods.add('online');
                                } else {
                                  _methods.remove('online');
                                }
                              }),
                      ),
                      FilterChip(
                        label: const Text('সরাসরি (চেম্বার)'),
                        selected: _methods.contains('inPerson'),
                        onSelected: _busy
                            ? null
                            : (selected) => setState(() {
                                if (selected) {
                                  _methods.add('inPerson');
                                } else {
                                  _methods.remove('inPerson');
                                }
                              }),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const FieldLabel('পরামর্শের ভাষা'),
                  Wrap(
                    spacing: 10,
                    children: [
                      for (final language in const ['বাংলা', 'English'])
                        FilterChip(
                          label: Text(language),
                          selected: _languages.contains(language),
                          onSelected: _busy
                              ? null
                              : (selected) => setState(() {
                                  if (selected) {
                                    _languages.add(language);
                                  } else {
                                    _languages.remove(language);
                                  }
                                }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const FieldLabel('প্রতি সেশনের সময়'),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final minutes in const [10, 15, 20, 30, 45, 60])
                        ChoiceChip(
                          label: Text('$minutes মিনিট'),
                          selected: _duration == minutes,
                          onSelected: _busy
                              ? null
                              : (selected) {
                                  if (selected) {
                                    setState(() => _duration = minutes);
                                  }
                                },
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const FieldLabel('এখনকার অবস্থা'),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final status in DoctorProfile.onlineStatuses)
                        ChoiceChip(
                          label: Text(DoctorProfile.onlineStatusLabelBn(status)),
                          selected: _status == status,
                          onSelected: _busy
                              ? null
                              : (selected) {
                                  if (selected) {
                                    setState(() => _status = status);
                                  }
                                },
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const FieldLabel('সংক্ষিপ্ত পরিচিতি', optional: true),
                  TextField(
                    controller: _bioBn,
                    enabled: !_busy,
                    maxLines: 4,
                    decoration: const InputDecoration(),
                  ),
                ],
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 16),
              InlineMessage(message: _error!),
            ],
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: _busy
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('সংরক্ষণ করুন'),
            ),
            const SizedBox(height: 6),
            const Text(
              'যাচাইয়ের অবস্থা শুধু অ্যাডমিন পরিবর্তন করতে পারেন।',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11.5, color: DoctorPalette.muted),
            ),
          ],
        ),
      ),
    );
  }
}
