import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../models/doctor_credential.dart';
import '../models/doctor_profile.dart';
import '../services/auth_service.dart';
import '../services/doctor_repository.dart';
import '../theme.dart';
import '../widgets/section_card.dart';
import 'profile_screen.dart';

/// Application status while the doctor is not verified yet. It shows whether
/// the profile and the BMDC evidence reached the backend and lets the doctor
/// fix them without waiting for support.
class StatusScreen extends StatelessWidget {
  const StatusScreen({
    super.key,
    required this.profile,
    required this.repository,
  });

  final DoctorProfile profile;
  final DoctorRepository repository;

  Color get _statusColor =>
      profile.isRejected ? DoctorPalette.danger : DoctorPalette.warning;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('আবেদনের অবস্থা'),
        actions: [
          IconButton(
            tooltip: 'লগআউট',
            onPressed: () => DoctorAuth().signOut(),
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
                SectionCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      StatusPill(
                        label: DoctorProfile.verificationLabelBn(
                          profile.verificationStatus,
                        ),
                        color: _statusColor,
                        icon: profile.isRejected
                            ? Icons.error_outline
                            : Icons.hourglass_top,
                      ),
                      const SizedBox(height: 14),
                      Text(
                        profile.isRejected
                            ? 'আপনার আবেদনটি যাচাইয়ে উত্তীর্ণ হয়নি'
                            : 'আপনার আবেদন অ্যাডমিনের যাচাইয়ে আছে',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: DoctorPalette.ink,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        profile.isRejected
                            ? 'নিচের তথ্য হালনাগাদ করে আবার যাচাইয়ের জন্য অ্যাডমিনের সাথে যোগাযোগ করুন। '
                                  'প্রোফাইল বা কাগজপত্র অসম্পূর্ণ থাকলে সেটি সম্পূর্ণ করুন।'
                            : 'অ্যাডমিন আপনার পেশাগত তথ্য ও BMDC কাগজপত্র যাচাই করছেন। '
                                  'যাচাই সম্পন্ন হলে প্রোফাইলটি রোগীদের কাছে দেখা যাবে এবং অ্যাপের সব ফিচার চালু হবে।',
                        style: const TextStyle(
                          fontSize: 13,
                          color: DoctorPalette.muted,
                          height: 1.5,
                        ),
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
                        'জমা দেওয়া পেশাগত তথ্য',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: DoctorPalette.ink,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _SummaryRow(label: 'নাম', value: profile.nameBn),
                      _SummaryRow(label: 'বিশেষত্ব', value: profile.specialtyBn),
                      if (profile.hospitalBn.isNotEmpty)
                        _SummaryRow(label: 'কর্মস্থল', value: profile.hospitalBn),
                      _SummaryRow(
                        label: 'অভিজ্ঞতা',
                        value: '${profile.experienceYears} বছর',
                      ),
                      _SummaryRow(
                        label: 'কনসালটেশন ফি',
                        value: '${profile.consultationFeeTaka} টাকা',
                      ),
                      _SummaryRow(
                        label: 'মাধ্যম',
                        value: profile.consultationMethods
                            .map(
                              (method) =>
                                  method == 'online' ? 'অনলাইন' : 'সরাসরি',
                            )
                            .join(', '),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => ProfileScreen(
                              profile: profile,
                              repository: repository,
                            ),
                          ),
                        ),
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        label: const Text('প্রোফাইল সম্পাদনা'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                StreamBuilder<DoctorCredential?>(
                  stream: repository.watchCredential(profile.userId),
                  builder: (context, snapshot) {
                    final credential = snapshot.data;
                    final error = snapshot.hasError;
                    final loading =
                        snapshot.connectionState == ConnectionState.waiting;
                    return SectionCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'BMDC কাগজপত্র',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: DoctorPalette.ink,
                            ),
                          ),
                          const SizedBox(height: 12),
                          if (loading)
                            const LinearProgressIndicator(
                              minHeight: 3,
                              color: DoctorPalette.teal,
                            )
                          else if (error)
                            const InlineMessage(
                              message:
                                  'কাগজপত্রের অবস্থা পড়া যায়নি। নিচের বোতাম থেকে আবার পাঠানোর চেষ্টা করুন।',
                            )
                          else if (credential == null || !credential.hasDocument)
                            const InlineMessage(
                              message:
                                  'BMDC কাগজপত্র এখনো সংরক্ষিত হয়নি। যাচাইয়ের জন্য এটি পাঠানো জরুরি।',
                            )
                          else ...[
                            _SummaryRow(
                              label: 'রেজিস্ট্রেশন নম্বর',
                              value: credential.bmdcNumber,
                            ),
                            if (credential.fullNameOnCertificate.isNotEmpty)
                              _SummaryRow(
                                label: 'সার্টিফিকেটের নাম',
                                value: credential.fullNameOnCertificate,
                              ),
                            if (credential.documentName.isNotEmpty)
                              _SummaryRow(
                                label: 'ফাইল',
                                value: credential.documentName,
                              ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                const Icon(
                                  Icons.check_circle,
                                  size: 16,
                                  color: DoctorPalette.teal,
                                ),
                                const SizedBox(width: 6),
                                const Expanded(
                                  child: Text(
                                    'যাচাইকারী অ্যাডমিনের কাছে সংরক্ষিত',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: DoctorPalette.teal,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: () => showDialog<bool>(
                              context: context,
                              builder: (_) => _BmdcDialog(
                                userId: profile.userId,
                                repository: repository,
                                initial: credential,
                              ),
                            ),
                            icon: const Icon(Icons.upload_file_outlined, size: 18),
                            label: Text(
                              credential == null
                                  ? 'কাগজপত্র পাঠান'
                                  : 'কাগজপত্র পরিবর্তন করুন',
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(height: 14),
                const SectionCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'যাচাই চলাকালীন',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: DoctorPalette.ink,
                        ),
                      ),
                      SizedBox(height: 8),
                      Text(
                        'অ্যাপয়েন্টমেন্ট, সময়সূচি, কনটেন্ট আপলোড ও প্রেসক্রিপশন — '
                        'এই মডিউলগুলো যাচাই সম্পন্ন হওয়ার পর চালু হয়। এখন আপনি প্রোফাইল ও '
                        'কাগজপত্র হালনাগাদ করতে পারবেন।',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: DoctorPalette.muted,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 118,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12.5,
                color: DoctorPalette.muted,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value.isEmpty ? '—' : value,
              style: const TextStyle(
                fontSize: 13,
                color: DoctorPalette.ink,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Re-submits the BMDC number and certificate without leaving the app.
class _BmdcDialog extends StatefulWidget {
  const _BmdcDialog({
    required this.userId,
    required this.repository,
    this.initial,
  });

  final String userId;
  final DoctorRepository repository;
  final DoctorCredential? initial;

  @override
  State<_BmdcDialog> createState() => _BmdcDialogState();
}

class _BmdcDialogState extends State<_BmdcDialog> {
  late final TextEditingController _number;
  late final TextEditingController _name;

  String _fileName = '';
  String _mimeType = '';
  Uint8List? _bytes;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _number = TextEditingController(text: widget.initial?.bmdcNumber ?? '');
    _name = TextEditingController(
      text: widget.initial?.fullNameOnCertificate ?? '',
    );
  }

  @override
  void dispose() {
    _number.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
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
        setState(() => _error = 'ফাইলটি পড়া যায়নি। আবার চেষ্টা করুন।');
        return;
      }
      if (bytes.length > DoctorCredential.maxDocumentBytes) {
        setState(() => _error = 'ফাইলের আকার সর্বোচ্চ ৪০০ KB হতে পারবে।');
        return;
      }
      setState(() {
        _fileName = file.name;
        _mimeType = mime;
        _bytes = bytes;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = 'ফাইল নির্বাচন করা যায়নি: $error');
    }
  }

  Future<void> _submit() async {
    final bmdc = _number.text.trim();
    if (!RegExp(r'^[0-9A-Za-z/-]{4,40}$').hasMatch(bmdc)) {
      setState(() => _error = 'BMDC রেজিস্ট্রেশন নম্বর সঠিকভাবে লিখুন।');
      return;
    }
    if (_bytes == null && (widget.initial?.hasDocument != true)) {
      setState(() => _error = 'কাগজপত্রের ছবি বা PDF সংযুক্ত করুন।');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final credential = _bytes == null
          ? DoctorCredential(
              userId: widget.userId,
              bmdcNumber: bmdc,
              fullNameOnCertificate: _name.text.trim(),
              bmdcCouncil: widget.initial?.bmdcCouncil ??
                  DoctorCredential.defaultCouncil,
              documentName: widget.initial?.documentName ?? '',
              documentType: widget.initial?.documentType ?? '',
              documentData: widget.initial?.documentData ?? '',
              documentSizeBytes: widget.initial?.documentSizeBytes ?? 0,
            )
          : DoctorCredential.withDocument(
              userId: widget.userId,
              bmdcNumber: bmdc,
              fullNameOnCertificate: _name.text.trim(),
              fileName: _fileName,
              mimeType: _mimeType,
              bytes: _bytes!,
            );
      if (credential == null) {
        setState(() {
          _busy = false;
          _error = 'ফাইলটি গ্রহণ করা যায়নি। অন্য ফাইল দিয়ে চেষ্টা করুন।';
        });
        return;
      }
      await widget.repository.submitCredential(credential);
      if (!mounted) return;
      Navigator.of(context).pop(true);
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
    return AlertDialog(
      title: const Text('BMDC কাগজপত্র'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const FieldLabel('রেজিস্ট্রেশন নম্বর'),
              TextField(
                controller: _number,
                enabled: !_busy,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(hintText: 'যেমন: A-12345'),
              ),
              const SizedBox(height: 14),
              const FieldLabel('সার্টিফিকেটে থাকা নাম', optional: true),
              TextField(
                controller: _name,
                enabled: !_busy,
                decoration: const InputDecoration(hintText: 'পূর্ণ নাম'),
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: _busy ? null : _pick,
                icon: const Icon(Icons.attach_file, size: 18),
                label: Text(
                  _fileName.isEmpty ? 'ফাইল সংযুক্ত করুন' : _fileName,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'PDF, JPG বা PNG — সর্বোচ্চ ৪০০ KB',
                style: TextStyle(fontSize: 11.5, color: DoctorPalette.muted),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                InlineMessage(message: _error!),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: const Text('বাতিল'),
        ),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('পাঠান'),
        ),
      ],
    );
  }
}
