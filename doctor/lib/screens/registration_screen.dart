import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../models/doctor_credential.dart';
import '../models/doctor_profile.dart';
import '../services/auth_service.dart';
import '../services/doctor_repository.dart';
import '../theme.dart';
import '../widgets/section_card.dart';

/// Two-step registration for a signed-in doctor who has no `professionals`
/// document yet: professional information, then BMDC evidence and submission.
///
/// The records written here are exactly the ones the existing RelaxMet admin
/// panel reviews, so verification reuses the current workflow instead of a
/// parallel one.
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
  final _nameBn = TextEditingController();
  final _nameEn = TextEditingController();
  final _specialtyBn = TextEditingController();
  final _specialtyEn = TextEditingController();
  final _subSpecialtyBn = TextEditingController();
  final _qualifications = TextEditingController();
  final _hospitalBn = TextEditingController();
  final _experience = TextEditingController();
  final _feeTaka = TextEditingController();
  final _bioBn = TextEditingController();
  final _bmdcNumber = TextEditingController();
  final _bmdcName = TextEditingController();

  final Set<String> _methods = {'online'};
  final Set<String> _languages = {'বাংলা'};

  int _step = 0;
  int _duration = 20;
  bool _busy = false;
  bool _declared = false;

  String _documentName = '';
  String _documentType = '';
  Uint8List? _documentBytes;

  String? _error;
  String? _bmdcError;

  static const _specialtyHints = [
    'মেডিসিন',
    'কার্ডিওলজি',
    'স্নায়ুরোগ',
    'শিশু বিশেষজ্ঞ',
    'স্ত্রীরোগ ও প্রসূতি',
    'চর্ম ও যৌনরোগ',
    'মানসিক রোগ',
    'অর্থোপেডিক সার্জারি',
  ];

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
      _bmdcNumber,
      _bmdcName,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _goToBmdcStep() {
    final nameBn = _nameBn.text.trim();
    final specialtyBn = _specialtyBn.text.trim();
    final fee = int.tryParse(_feeTaka.text.trim());
    final experience = int.tryParse(_experience.text.trim()) ?? 0;

    if (nameBn.isEmpty) {
      setState(() => _error = 'ডাক্তারের নাম (বাংলায়) লিখুন।');
      return;
    }
    if (specialtyBn.isEmpty) {
      setState(() => _error = 'বিশেষত্ব (বাংলায়) লিখুন।');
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
    if (_languages.isEmpty) {
      setState(() => _error = 'কমপক্ষে একটি ভাষা নির্বাচন করুন।');
      return;
    }
    setState(() {
      _error = null;
      _step = 1;
    });
  }

  DoctorProfile _buildProfile() {
    return DoctorProfile(
      userId: widget.userId,
      nameBn: _nameBn.text.trim(),
      nameEn: _nameEn.text.trim(),
      specialtyBn: _specialtyBn.text.trim(),
      specialtyEn: _specialtyEn.text.trim(),
      subSpecialtyBn: _subSpecialtyBn.text.trim(),
      qualificationsBn: _qualifications.text.trim(),
      hospitalBn: _hospitalBn.text.trim(),
      experienceYears: int.tryParse(_experience.text.trim()) ?? 0,
      consultationFeeCents: (int.tryParse(_feeTaka.text.trim()) ?? 0) * 100,
      consultationMethods: _methods.toList(),
      languages: _languages.toList(),
      bioBn: _bioBn.text.trim(),
      consultationDurationMinutes: _duration,
    );
  }

  Future<void> _pickDocument() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png'],
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;
      final file = result.files.first;
      final bytes = file.bytes;
      final extension = (file.extension ?? '').toLowerCase();
      final mime = switch (extension) {
        'pdf' => 'application/pdf',
        'jpg' || 'jpeg' => 'image/jpeg',
        'png' => 'image/png',
        _ => '',
      };
      if (bytes == null || mime.isEmpty) {
        setState(() => _bmdcError = 'ফাইলটি পড়া যায়নি। আবার চেষ্টা করুন।');
        return;
      }
      if (bytes.length > DoctorCredential.maxDocumentBytes) {
        setState(
          () => _bmdcError =
              'ফাইলের আকার সর্বোচ্চ ৪০০ KB হতে পারবে। ছবিটি ছোট করে আবার চেষ্টা করুন।',
        );
        return;
      }
      setState(() {
        _documentName = file.name;
        _documentType = mime;
        _documentBytes = bytes;
        _bmdcError = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _bmdcError = 'ফাইল নির্বাচন করা যায়নি: $error');
    }
  }

  Future<void> _submit() async {
    final bmdc = _bmdcNumber.text.trim();
    if (!RegExp(r'^[0-9A-Za-z/-]{4,40}$').hasMatch(bmdc)) {
      setState(
        () => _bmdcError = 'BMDC রেজিস্ট্রেশন নম্বর সঠিকভাবে লিখুন (যেমন: A-12345)।',
      );
      return;
    }
    if (_documentBytes == null) {
      setState(
        () => _bmdcError = 'BMDC সার্টিফিকেট বা রেজিস্ট্রেশন কাগজের ছবি/PDF সংযুক্ত করুন।',
      );
      return;
    }
    if (!_declared) {
      setState(
        () => _bmdcError = 'তথ্য সঠিক ও BMDC নিবন্ধিত — এই ঘোষণায় সম্মতি দিন।',
      );
      return;
    }

    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _busy = true;
      _bmdcError = null;
      _error = null;
    });

    try {
      await widget.repository.createProfile(
        _buildProfile(),
        email: DoctorAuth().currentUser?.email ?? '',
      );

      Object? credentialError;
      try {
        final credential = DoctorCredential.withDocument(
          userId: widget.userId,
          bmdcNumber: bmdc,
          fullNameOnCertificate: _bmdcName.text.trim(),
          fileName: _documentName,
          mimeType: _documentType,
          bytes: _documentBytes!,
        );
        if (credential == null) {
          credentialError = 'ফাইলটি গ্রহণ করা যায়নি।';
        } else {
          await widget.repository.submitCredential(credential);
        }
      } catch (error) {
        credentialError = error;
      }

      messenger.showSnackBar(
        SnackBar(
          content: Text(
            credentialError == null
                ? 'আবেদন জমা হয়েছে। অ্যাডমিন যাচাইয়ের পর প্রোফাইল প্রকাশিত হবে।'
                : 'প্রোফাইল জমা হয়েছে, তবে BMDC কাগজপত্র সংরক্ষণ হয়নি '
                      '(${dataErrorMessage(credentialError)})। '
                      'অবস্থা পর্দা থেকে আবার পাঠান।',
          ),
          duration: const Duration(seconds: 6),
        ),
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
      appBar: AppBar(
        title: const Text('রেজিস্ট্রেশন'),
        actions: [
          IconButton(
            tooltip: 'লগআউট',
            onPressed: _busy ? null : () => DoctorAuth().signOut(),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              children: [
                StepHeader(
                  step: _step + 1,
                  total: 2,
                  title: _step == 0 ? 'প্রফেশনাল তথ্য' : 'BMDC যাচাই',
                  subtitle: _step == 0
                      ? 'রোগীরা এই তথ্যই দেখবেন। সঠিক ও পূর্ণ তথ্য দিন।'
                      : 'BMDC নিবন্ধন নম্বর ও কাগজপত্র দিন। এই তথ্য শুধু যাচাইকারী অ্যাডমিন দেখবেন।',
                ),
                const SizedBox(height: 20),
                if (_step == 0) _buildProfessionalStep() else _buildBmdcStep(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProfessionalStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const FieldLabel('ডাক্তারের নাম'),
              TextField(
                controller: _nameBn,
                enabled: !_busy,
                decoration: const InputDecoration(hintText: 'ডা. নাম লিখুন'),
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 16),
              const FieldLabel('Name in English', optional: true),
              TextField(
                controller: _nameEn,
                enabled: !_busy,
                decoration: const InputDecoration(hintText: 'Dr. Full Name'),
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 16),
              const FieldLabel('বিশেষত্ব'),
              TextField(
                controller: _specialtyBn,
                enabled: !_busy,
                decoration: const InputDecoration(hintText: 'যেমন: কার্ডিওলজি'),
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final hint in _specialtyHints)
                    ActionChip(
                      label: Text(hint),
                      onPressed: _busy
                          ? null
                          : () => setState(() => _specialtyBn.text = hint),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              const FieldLabel('Specialty in English', optional: true),
              TextField(
                controller: _specialtyEn,
                enabled: !_busy,
                decoration: const InputDecoration(hintText: 'Cardiology'),
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 16),
              const FieldLabel('উপ-বিশেষত্ব', optional: true),
              TextField(
                controller: _subSpecialtyBn,
                enabled: !_busy,
                decoration: const InputDecoration(hintText: 'যেমন: ইন্টারভেনশনাল'),
                textInputAction: TextInputAction.next,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const FieldLabel('শিক্ষাগত যোগ্যতা', optional: true),
              TextField(
                controller: _qualifications,
                enabled: !_busy,
                maxLines: 2,
                decoration: const InputDecoration(
                  hintText: 'MBBS, FCPS (Medicine)',
                ),
              ),
              const SizedBox(height: 16),
              const FieldLabel('কর্মস্থল / হাসপাতাল', optional: true),
              TextField(
                controller: _hospitalBn,
                enabled: !_busy,
                decoration: const InputDecoration(
                  hintText: 'যেমন: ঢাকা মেডিকেল কলেজ হাসপাতাল',
                ),
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 16),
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
                          decoration: const InputDecoration(hintText: '5'),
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
                          decoration: const InputDecoration(hintText: '500'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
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
              const SizedBox(height: 18),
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
              const SizedBox(height: 18),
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
              const FieldLabel('সংক্ষিপ্ত পরিচিতি', optional: true),
              TextField(
                controller: _bioBn,
                enabled: !_busy,
                maxLines: 4,
                decoration: const InputDecoration(
                  hintText: 'আপনার অভিজ্ঞতা ও সেবার ধরন সংক্ষেপে লিখুন।',
                ),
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
          onPressed: _busy ? null : _goToBmdcStep,
          child: const Text('পরবর্তী ধাপ'),
        ),
      ],
    );
  }

  Widget _buildBmdcStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const FieldLabel('BMDC রেজিস্ট্রেশন নম্বর'),
              TextField(
                controller: _bmdcNumber,
                enabled: !_busy,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(hintText: 'যেমন: A-12345'),
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 16),
              const FieldLabel('সার্টিফিকেটে থাকা নাম', optional: true),
              TextField(
                controller: _bmdcName,
                enabled: !_busy,
                decoration: const InputDecoration(hintText: 'সার্টিফিকেটের পূর্ণ নাম'),
              ),
              const SizedBox(height: 18),
              const FieldLabel('BMDC কাগজপত্র'),
              InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: _busy ? null : _pickDocument,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 18,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: DoctorPalette.line),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _documentBytes == null
                            ? Icons.upload_file_outlined
                            : Icons.check_circle_outline,
                        color: _documentBytes == null
                            ? DoctorPalette.muted
                            : DoctorPalette.teal,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _documentBytes == null
                                  ? 'ছবি বা PDF সংযুক্ত করুন'
                                  : _documentName,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: DoctorPalette.ink,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              _documentBytes == null
                                  ? 'PDF, JPG বা PNG — সর্বোচ্চ ৪০০ KB'
                                  : '${(_documentBytes!.length / 1024).toStringAsFixed(0)} KB • পরিবর্তন করতে ট্যাপ করুন',
                              style: const TextStyle(
                                fontSize: 12,
                                color: DoctorPalette.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Firebase Storage ব্যতীত প্রকল্পে ফাইলটি ডাক্তারের রেকর্ডের সাথে '
                'সরাসরি সংরক্ষিত হয় এবং শুধু যাচাইকারী অ্যাডমিন পড়তে পারেন।',
                style: TextStyle(
                  fontSize: 11.5,
                  color: DoctorPalette.muted,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 18),
              CheckboxListTile(
                value: _declared,
                onChanged: _busy
                    ? null
                    : (value) => setState(() => _declared = value ?? false),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: const Text(
                  'আমি নিশ্চিত করছি যে দেওয়া তথ্য সঠিক এবং আমি BMDC নিবন্ধিত চিকিৎসক।',
                  style: TextStyle(fontSize: 13, height: 1.4),
                ),
              ),
            ],
          ),
        ),
        if (_bmdcError != null || _error != null) ...[
          const SizedBox(height: 16),
          InlineMessage(message: _bmdcError ?? _error!),
        ],
        const SizedBox(height: 20),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: Colors.white,
                  ),
                )
              : const Text('আবেদন জমা দিন'),
        ),
        TextButton(
          onPressed: _busy ? null : () => setState(() => _step = 0),
          child: const Text('আগের ধাপে ফিরুন'),
        ),
      ],
    );
  }
}
