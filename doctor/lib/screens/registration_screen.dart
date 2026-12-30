import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/bn_format.dart';
import '../models/doctor_credential.dart';
import '../models/doctor_profile.dart';
import '../services/auth_service.dart';
import '../services/doctor_repository.dart';
import '../theme.dart';
import '../widgets/app_widgets.dart';
import '../widgets/doctor_logo.dart';
import 'auth_screen.dart';

/// Four-step registration wizard: identity, professional details, BMDC
/// evidence, review. Submitting creates the doctor's own `professionals`
/// document and the `doctorCredentials` evidence record; verification stays
/// with the admin panel.
class RegistrationScreen extends StatefulWidget {
  const RegistrationScreen({
    super.key,
    required this.userId,
    required this.repository,
  });

  final String userId;
  final DoctorRepository repository;

  @override
  State<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends State<RegistrationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameBn = TextEditingController();
  final _nameEn = TextEditingController();
  final _specialtyBn = TextEditingController();
  final _subSpecialtyBn = TextEditingController();
  final _qualifications = TextEditingController();
  final _hospital = TextEditingController();
  final _experience = TextEditingController();
  final _fee = TextEditingController(text: '500');
  final _bio = TextEditingController();
  final _bmdc = TextEditingController();

  int _step = 0;
  bool _busy = false;
  bool _accepted = false;
  String? _error;
  String _language = 'বাংলা';
  final Set<String> _methods = {'online'};
  DoctorCredential? _credential;
  Uint8List? _documentBytes;
  String _documentType = '';
  String _documentName = '';

  static const _stepTitles = [
    'ব্যক্তিগত তথ্য',
    'পেশাগত তথ্য',
    'BMDC ও ডকুমেন্ট',
    'পর্যালোচনা',
  ];
  static const _stepSubtitles = [
    'রোগীরা এই নামেই আপনাকে দেখতে পাবেন।',
    'আপনার বিশেষত্ব, অভিজ্ঞতা ও কনসালটেশন ফি দিন।',
    'BMDC নিবন্ধন নম্বর ও একটি সনদ/প্রমাণপত্র সংযুক্ত করুন।',
    'সব তথ্য একবার দেখে নিন, তারপর আবেদন জমা দিন।',
  ];

  @override
  void dispose() {
    for (final controller in [
      _nameBn,
      _nameEn,
      _specialtyBn,
      _subSpecialtyBn,
      _qualifications,
      _hospital,
      _experience,
      _fee,
      _bio,
      _bmdc,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDocument() async {
    setState(() => _error = null);
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png'],
        withData: true,
      );
      final file = result?.files.single;
      if (file == null) return;
      final bytes = file.bytes;
      if (bytes == null || bytes.isEmpty) {
        setState(() => _error = 'ফাইলটি পড়া যায়নি। আবার চেষ্টা করুন।');
        return;
      }
      final extension = (file.extension ?? '').toLowerCase();
      final mime = switch (extension) {
        'pdf' => 'application/pdf',
        'png' => 'image/png',
        _ => 'image/jpeg',
      };
      if (bytes.length > DoctorCredential.maxDocumentBytes) {
        setState(
          () => _error =
              'ফাইলটি অনেক বড় (${bnDigits((bytes.length / 1024).round())} KB)। '
              'সর্বোচ্চ ${bnDigits(390)} KB অনুমোদিত।',
        );
        return;
      }
      setState(() {
        _documentBytes = bytes;
        _documentType = mime;
        _documentName = file.name;
      });
    } catch (error) {
      setState(() => _error = 'ফাইল নির্বাচন করা যায়নি: $error');
    }
  }

  bool _validateStep() {
    final formOk = _formKey.currentState?.validate() ?? false;
    if (!formOk) return false;
    if (_step == 1 && _specialtyBn.text.trim().isEmpty) {
      setState(() => _error = 'আপনার বিশেষত্ব লিখুন (যেমন: মেডিসিন বিশেষজ্ঞ)।');
      return false;
    }
    if (_step == 2) {
      final number = _bmdc.text.trim();
      if (!RegExp(r'^[0-9A-Za-z/-]{4,40}$').hasMatch(number)) {
        setState(
          () => _error = 'BMDC নম্বরটি সঠিকভাবে লিখুন (কমপক্ষে ৪ অক্ষর/অঙ্ক)।',
        );
        return false;
      }
      if (_credential == null) {
        setState(() => _error = 'BMDC সনদ বা প্রমাণপত্র সংযুক্ত করুন।');
        return false;
      }
    }
    setState(() => _error = null);
    return true;
  }

  void _next() {
    if (!_validateStep()) return;
    if (_step == 2) {
      final credential = DoctorCredential.withDocument(
        userId: widget.userId,
        bmdcNumber: _bmdc.text,
        fullNameOnCertificate: _nameBn.text,
        fileName: _documentName,
        mimeType: _documentType,
        bytes: _documentBytes ?? Uint8List(0),
      );
      if (credential == null) {
        setState(
          () => _error =
              'ডকুমেন্টটি গ্রহণযোগ্য নয়। PDF, JPG বা PNG (সর্বোচ্চ ৩৯০ KB) দিন।',
        );
        return;
      }
      _credential = credential;
    }
    FocusScope.of(context).unfocus();
    setState(() => _step = (_step + 1).clamp(0, 3));
  }

  void _back() {
    if (_step == 0) {
      Navigator.of(context).maybePop();
      return;
    }
    setState(() {
      _step -= 1;
      _error = null;
    });
  }

  Future<void> _submit() async {
    if (!_accepted) {
      setState(() => _error = 'তথ্য সঠিক থাকলে নিচের ঘরটি টিক দিন।');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final profile = DoctorProfile(
        userId: widget.userId,
        nameBn: _nameBn.text.trim(),
        nameEn: _nameEn.text.trim(),
        specialtyBn: _specialtyBn.text.trim(),
        specialtyEn: '',
        subSpecialtyBn: _subSpecialtyBn.text.trim(),
        qualificationsBn: _qualifications.text.trim(),
        hospitalBn: _hospital.text.trim(),
        experienceYears: int.tryParse(_experience.text.trim()) ?? 0,
        consultationFeeCents: (int.tryParse(_fee.text.trim()) ?? 0) * 100,
        consultationMethods: _methods.isEmpty
            ? const ['online']
            : _methods.toList(),
        languages: [_language],
        bioBn: _bio.text.trim(),
        onlineStatus: 'offline',
        active: true,
      );
      final email = FirebaseAuth.instance.currentUser?.email ?? '';
      await widget.repository.createProfile(profile, email: email);
      final credential = _credential;
      if (credential == null) {
        throw StateError('BMDC সনদ সংযুক্ত হয়নি।');
      }
      await widget.repository.submitCredential(credential);
      if (!mounted) return;
      showAppSnack(
        context,
        'আবেদন জমা হয়েছে। অ্যাডমিন যাচাই সম্পন্ন হলে আপনি অ্যাপ ব্যবহার করতে পারবেন।',
      );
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
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
              child: Row(
                children: [
                  IconButton(
                    onPressed: _busy ? null : _back,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                    alignment: Alignment.centerLeft,
                    icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
                  ),
                  const Spacer(),
                  const DoctorWordmark(fontSize: 14),
                  const Spacer(),
                  TextButton(
                    onPressed: _busy ? null : () => DoctorAuth().signOut(),
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(0, 32),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text(
                      'লগআউট',
                      style: TextStyle(
                        fontSize: 12,
                        color: DoctorPalette.muted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                child: PageBody(
                  maxWidth: 520,
                  padding: const EdgeInsets.fromLTRB(18, 6, 18, 26),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _StepIndicator(step: _step),
                        const SizedBox(height: 18),
                        Text(
                          _stepTitles[_step],
                          style: DoctorText.display.copyWith(fontSize: 22),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _stepSubtitles[_step],
                          style: DoctorText.caption.copyWith(fontSize: 12.5),
                        ),
                        const SizedBox(height: 18),
                        AppCard(
                          padding: const EdgeInsets.all(16),
                          child: switch (_step) {
                            0 => _buildPersonal(),
                            1 => _buildProfessional(),
                            2 => _buildCredentials(),
                            _ => _buildReview(),
                          },
                        ),
                        if (_error != null) ...[
                          const SizedBox(height: 12),
                          InlineError(message: _error!),
                        ],
                        const SizedBox(height: 18),
                        if (_step < 3)
                          PrimaryButton(
                            label: 'পরবর্তী ধাপ',
                            icon: Icons.arrow_forward_rounded,
                            onPressed: _busy ? null : _next,
                          )
                        else
                          PrimaryButton(
                            label: 'আবেদন জমা দিন',
                            icon: Icons.verified_outlined,
                            loading: _busy,
                            onPressed: _busy ? null : _submit,
                          ),
                        const SizedBox(height: 10),
                        Center(
                          child: Text(
                            'ধাপ ${bnDigits(_step + 1)} / ${bnDigits(4)} • '
                            'অ্যাডমিন অনুমোদনের আগে কোনো তথ্য প্রকাশিত হয় না',
                            style: const TextStyle(
                              fontSize: 10.5,
                              color: DoctorPalette.muted,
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
      ),
    );
  }

  Widget _buildPersonal() {
    final email = FirebaseAuth.instance.currentUser?.email ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _FieldLabel('পুরো নাম (বাংলায়)'),
        TextFormField(
          controller: _nameBn,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            hintText: 'ডা. রফিকুল ইসলাম',
            prefixIcon: Icon(Icons.person_outline, size: 19),
          ),
          validator: (value) {
            if ((value ?? '').trim().length < 3) {
              return 'কমপক্ষে ৩ অক্ষরের নাম লিখুন';
            }
            return null;
          },
        ),
        const SizedBox(height: 14),
        const _FieldLabel('নাম (ইংরেজিতে)', optional: true),
        TextFormField(
          controller: _nameEn,
          textInputAction: TextInputAction.next,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            hintText: 'Dr. Rafiqul Islam',
            prefixIcon: Icon(Icons.badge_outlined, size: 19),
          ),
        ),
        const SizedBox(height: 14),
        const _FieldLabel('ইমেইল'),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
          decoration: BoxDecoration(
            color: const Color(0xFFF2F5F3),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: DoctorPalette.line),
          ),
          child: Row(
            children: [
              const Icon(Icons.mail_outline, size: 19, color: DoctorPalette.muted),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  email.isEmpty ? 'ইমেইল পাওয়া যায়নি' : email,
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: DoctorPalette.muted,
                  ),
                ),
              ),
              const Icon(Icons.lock_outline, size: 15, color: DoctorPalette.muted),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const _FieldLabel('পরামর্শের ভাষা'),
        Wrap(
          spacing: 8,
          children: [
            for (final language in const ['বাংলা', 'English', 'বাংলা ও English'])
              ChoiceChip(
                label: Text(language),
                selected: _language == language,
                onSelected: (_) => setState(() => _language = language),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildProfessional() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _FieldLabel('বিশেষত্ব'),
        TextFormField(
          controller: _specialtyBn,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            hintText: 'মেডিসিন বিশেষজ্ঞ',
            prefixIcon: Icon(Icons.medical_services_outlined, size: 19),
          ),
          validator: (value) {
            if ((value ?? '').trim().isEmpty) return 'বিশেষত্ব লিখুন';
            return null;
          },
        ),
        const SizedBox(height: 14),
        const _FieldLabel('সাব-স্পেশালিটি', optional: true),
        TextFormField(
          controller: _subSpecialtyBn,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            hintText: 'ডায়াবেটিস ও হরমোন',
            prefixIcon: Icon(Icons.category_outlined, size: 19),
          ),
        ),
        const SizedBox(height: 14),
        const _FieldLabel('ডিগ্রি / যোগ্যতা', optional: true),
        TextFormField(
          controller: _qualifications,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            hintText: 'MBBS, FCPS (Medicine)',
            prefixIcon: Icon(Icons.school_outlined, size: 19),
          ),
        ),
        const SizedBox(height: 14),
        const _FieldLabel('হাসপাতাল / চেম্বার', optional: true),
        TextFormField(
          controller: _hospital,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            hintText: 'ঢাকা মেডিকেল কলেজ হাসপাতাল',
            prefixIcon: Icon(Icons.local_hospital_outlined, size: 19),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _FieldLabel('অভিজ্ঞতা (বছর)'),
                  TextFormField(
                    controller: _experience,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(hintText: '৫'),
                    validator: (value) {
                      final parsed = int.tryParse((value ?? '').trim());
                      if (parsed == null) return 'বছর লিখুন';
                      if (parsed < 0 || parsed > 60) return '০–৬০ এর মধ্যে';
                      return null;
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _FieldLabel('ফি (টাকা)'),
                  TextFormField(
                    controller: _fee,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(hintText: '৫০০'),
                    validator: (value) {
                      final parsed = int.tryParse((value ?? '').trim());
                      if (parsed == null || parsed < 0) return 'সঠিক ফি দিন';
                      if (parsed > 50000) return 'সর্বোচ্চ ৫০,০০০';
                      return null;
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        const _FieldLabel('কনসালটেশনের ধরন'),
        Wrap(
          spacing: 8,
          children: [
            for (final option in const [
              ('online', 'অনলাইন ভিডিও'),
              ('inPerson', 'চেম্বারে সরাসরি'),
            ])
              FilterChip(
                label: Text(option.$2),
                selected: _methods.contains(option.$1),
                onSelected: (selected) => setState(() {
                  if (selected) {
                    _methods.add(option.$1);
                  } else if (_methods.length > 1) {
                    _methods.remove(option.$1);
                  }
                }),
              ),
          ],
        ),
        const SizedBox(height: 14),
        const _FieldLabel('সংক্ষিপ্ত পরিচিতি', optional: true),
        TextFormField(
          controller: _bio,
          maxLines: 4,
          maxLength: 500,
          decoration: const InputDecoration(
            hintText: 'আপনার অভিজ্ঞতা ও চিকিৎসা পদ্ধতি সম্পর্কে দুই-তিন বাক্য লিখুন।',
            alignLabelWithHint: true,
          ),
        ),
      ],
    );
  }

  Widget _buildCredentials() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _FieldLabel('BMDC নিবন্ধন নম্বর'),
        TextFormField(
          controller: _bmdc,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(
            hintText: 'যেমন: A-12345',
            prefixIcon: Icon(Icons.confirmation_number_outlined, size: 19),
          ),
          validator: (value) {
            if ((value ?? '').trim().isEmpty) return 'BMDC নম্বর লিখুন';
            return null;
          },
        ),
        const SizedBox(height: 14),
        const _FieldLabel('সনদে লেখা নাম'),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
          decoration: BoxDecoration(
            color: const Color(0xFFF2F5F3),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: DoctorPalette.line),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.person_pin_outlined,
                size: 19,
                color: DoctorPalette.muted,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _nameBn.text.trim().isEmpty
                      ? 'আগের ধাপে নাম লিখুন'
                      : _nameBn.text.trim(),
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: DoctorPalette.ink,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const _FieldLabel('BMDC সনদ / প্রমাণপত্র'),
        GestureDetector(
          onTap: _busy ? null : _pickDocument,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _documentName.isEmpty
                  ? DoctorPalette.mintSoft
                  : DoctorPalette.greenSoft,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: _documentName.isEmpty
                    ? DoctorPalette.mint
                    : DoctorPalette.green.withValues(alpha: 0.4),
                width: 1.2,
              ),
            ),
            child: Column(
              children: [
                Icon(
                  _documentName.isEmpty
                      ? Icons.upload_file_outlined
                      : Icons.verified_outlined,
                  size: 26,
                  color: _documentName.isEmpty
                      ? DoctorPalette.teal
                      : DoctorPalette.green,
                ),
                const SizedBox(height: 8),
                Text(
                  _documentName.isEmpty ? 'ফাইল নির্বাচন করুন' : _documentName,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: DoctorPalette.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _documentName.isEmpty
                      ? 'PDF, JPG বা PNG • সর্বোচ্চ ৩৯০ KB'
                      : '${bnDigits(((_documentBytes?.length ?? 0) / 1024).round())} KB • '
                            'পরিবর্তন করতে আবার চাপুন',
                  style: DoctorText.caption.copyWith(fontSize: 11),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: const [
            Icon(Icons.info_outline, size: 14, color: DoctorPalette.muted),
            SizedBox(width: 6),
            Expanded(
              child: Text(
                'সনদ শুধুমাত্র RelaxMet যাচাই দল দেখতে পান। ডকুমেন্টটি পড়া যায় '
                'কিনা নিশ্চিত করুন — অস্পষ্ট ছবি আবেদন বিলম্বিত করে।',
                style: TextStyle(
                  fontSize: 11,
                  color: DoctorPalette.muted,
                  height: 1.5,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildReview() {
    final fee = int.tryParse(_fee.text.trim()) ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InfoRow(
          icon: Icons.person_outline,
          label: 'নাম',
          value: _nameBn.text.trim(),
        ),
        const Divider(),
        InfoRow(
          icon: Icons.medical_services_outlined,
          label: 'বিশেষত্ব',
          value: _specialtyBn.text.trim(),
        ),
        const Divider(),
        InfoRow(
          icon: Icons.local_hospital_outlined,
          label: 'হাসপাতাল / চেম্বার',
          value: _hospital.text.trim(),
        ),
        const Divider(),
        InfoRow(
          icon: Icons.timelapse_outlined,
          label: 'অভিজ্ঞতা',
          value: '${bnDigits(_experience.text.trim())} বছর',
        ),
        const Divider(),
        InfoRow(
          icon: Icons.payments_outlined,
          label: 'কনসালটেশন ফি',
          value: formatTaka(fee * 100),
        ),
        const Divider(),
        InfoRow(
          icon: Icons.confirmation_number_outlined,
          label: 'BMDC নম্বর',
          value: _bmdc.text.trim(),
        ),
        const Divider(),
        InfoRow(
          icon: Icons.attachment_outlined,
          label: 'সংযুক্ত ডকুমেন্ট',
          value: _documentName,
        ),
        const SizedBox(height: 12),
        GestureDetector(
          onTap: () => setState(() => _accepted = !_accepted),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 22,
                height: 22,
                child: Checkbox(
                  value: _accepted,
                  activeColor: DoctorPalette.teal,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(5),
                  ),
                  onChanged: (value) =>
                      setState(() => _accepted = value ?? false),
                ),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'আমি নিশ্চিত করছি যে সব তথ্য সত্য এবং আমি BMDC নিবন্ধিত ডাক্তার। '
                  'মিথ্যা তথ্য অ্যাকাউন্ট বাতিলের কারণ হতে পারে।',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: DoctorPalette.ink,
                    height: 1.5,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text, {this.optional = false});

  final String text;
  final bool optional;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Text(
            text,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: DoctorPalette.ink,
            ),
          ),
          if (optional)
            const Text(
              '  ঐচ্ছিক',
              style: TextStyle(fontSize: 10.5, color: DoctorPalette.muted),
            ),
        ],
      ),
    );
  }
}

class _StepIndicator extends StatelessWidget {
  const _StepIndicator({required this.step});

  final int step;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var index = 0; index < 4; index += 1) ...[
          Expanded(
            child: Container(
              height: 5,
              decoration: BoxDecoration(
                color: index <= step
                    ? DoctorPalette.teal
                    : DoctorPalette.line,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
          if (index < 3) const SizedBox(width: 6),
        ],
      ],
    );
  }
}
