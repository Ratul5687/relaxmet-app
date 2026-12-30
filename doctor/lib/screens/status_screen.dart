import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../l10n/bn_format.dart';
import '../models/doctor_credential.dart';
import '../models/doctor_profile.dart';
import '../services/auth_service.dart';
import '../services/doctor_repository.dart';
import '../theme.dart';
import '../widgets/app_widgets.dart';
import '../widgets/doctor_logo.dart';

/// Shown while the admin team reviews a registration, and when a submission was
/// rejected. A doctor can resubmit the BMDC evidence without losing the profile.
class StatusScreen extends StatefulWidget {
  const StatusScreen({
    super.key,
    required this.profile,
    required this.repository,
  });

  final DoctorProfile profile;
  final DoctorRepository repository;

  @override
  State<StatusScreen> createState() => _StatusScreenState();
}

class _StatusScreenState extends State<StatusScreen> {
  bool _busy = false;
  String? _message;

  bool get _rejected => widget.profile.isRejected;

  Future<void> _resubmit() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png'],
        withData: true,
      );
      final file = result?.files.single;
      if (file == null) {
        setState(() => _busy = false);
        return;
      }
      final bytes = file.bytes;
      if (bytes == null || bytes.isEmpty) {
        setState(() {
          _busy = false;
          _message = 'ফাইলটি পড়া যায়নি। আবার চেষ্টা করুন।';
        });
        return;
      }
      if (bytes.length > DoctorCredential.maxDocumentBytes) {
        setState(() {
          _busy = false;
          _message = 'ফাইলটি অনেক বড়। সর্বোচ্চ ৩৯০ KB অনুমোদিত।';
        });
        return;
      }
      final extension = (file.extension ?? '').toLowerCase();
      final mime = switch (extension) {
        'pdf' => 'application/pdf',
        'png' => 'image/png',
        _ => 'image/jpeg',
      };
      final existing = await _firstCredential();
      final credential = DoctorCredential.withDocument(
        userId: widget.profile.userId,
        bmdcNumber: existing?.bmdcNumber ?? '',
        fullNameOnCertificate:
            existing?.fullNameOnCertificate ?? widget.profile.nameBn,
        fileName: file.name,
        mimeType: mime,
        bytes: bytes,
      );
      if (credential == null || credential.bmdcNumber.isEmpty) {
        setState(() {
          _busy = false;
          _message =
              'আগের BMDC নম্বরটি পাওয়া যায়নি। অ্যাডমিন সহায়তা নিন।';
        });
        return;
      }
      await widget.repository.submitCredential(credential);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = 'নতুন সনদ জমা হয়েছে। যাচাই দল শীঘ্রই পর্যালোচনা করবে।';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = dataErrorMessage(error);
      });
    }
  }

  Future<DoctorCredential?> _firstCredential() {
    return widget.repository
        .watchCredential(widget.profile.userId)
        .first
        .catchError((_) => null);
  }

  @override
  Widget build(BuildContext context) {
    final profile = widget.profile;
    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          children: [
            GradientHeader(
              radius: 28,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const DoctorLogoMark(size: 22),
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'RelaxMet Doctor',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: () => DoctorAuth().signOut(),
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.white70,
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(0, 30),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: const Text(
                          'লগআউট',
                          style: TextStyle(fontSize: 11.5),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  TagPill(
                    label: _rejected ? 'আবেদন গ্রহণ করা হয়নি' : 'যাচাই চলছে',
                    tone: _rejected ? PillTone.danger : PillTone.pending,
                    icon: _rejected
                        ? Icons.error_outline
                        : Icons.hourglass_top_rounded,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _rejected ? 'আরেকবার চেষ্টা করা যাবে' : 'আপনার আবেদন পর্যালোচনায় আছে',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _rejected
                        ? 'অ্যাডমিন টিম আপনার জমা দেওয়া তথ্য গ্রহণ করেনি। নিচে নতুন '
                              'সনদ জমা দিয়ে আবার আবেদন করতে পারেন।'
                        : 'RelaxMet যাচাই দল আপনার BMDC তথ্য যাচাই করছে। '
                              'অনুমোদনের পরই রোগীরা আপনাকে বুক করতে পারবেন।',
                    style: const TextStyle(
                      color: Color(0xFFC6D8E6),
                      fontSize: 12.5,
                      height: 1.55,
                    ),
                  ),
                ],
              ),
            ),
            PageBody(
              maxWidth: 560,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const InitialsAvatar(name: profile.nameBn, size: 46),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    profile.nameBn,
                                    style: DoctorText.subtitle.copyWith(
                                      fontSize: 15,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    profile.specialtyBn.isEmpty
                                        ? 'বিশেষত্ব দেওয়া হয়নি'
                                        : profile.specialtyBn,
                                    style: DoctorText.caption,
                                  ),
                                ],
                              ),
                            ),
                            TagPill(
                              label: DoctorProfile.verificationLabelBn(
                                profile.verificationStatus,
                              ),
                              tone: _rejected
                                  ? PillTone.danger
                                  : PillTone.pending,
                              dense: true,
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        const Divider(),
                        const SizedBox(height: 10),
                        const _CheckRow(
                          label: 'অ্যাকাউন্ট তৈরি',
                          done: true,
                        ),
                        const _CheckRow(
                          label: 'পেশাগত তথ্য সংরক্ষিত',
                          done: true,
                        ),
                        _CheckRow(
                          label: 'BMDC সনদ জমা',
                          done: true,
                          note: 'অ্যাডমিন শুধু দেখতে পারেন',
                        ),
                        _CheckRow(
                          label: 'অ্যাডমিন অনুমোদন',
                          done: false,
                          note: _rejected ? 'পুনরায় আবেদন প্রয়োজন' : 'সাধারণত ২৪–৪৮ ঘণ্টা',
                        ),
                      ],
                    ),
                  ),
                  if (_message != null) ...[
                    const SizedBox(height: 12),
                    InlineError(message: _message!),
                  ],
                  const SizedBox(height: 16),
                  PrimaryButton(
                    label: 'BMDC সনদ আবার জমা দিন',
                    icon: Icons.upload_file_outlined,
                    loading: _busy,
                    onPressed: _busy ? null : _resubmit,
                  ),
                  const SizedBox(height: 10),
                  SoftButton(
                    label: 'সহায়তা নিন',
                    icon: Icons.support_agent_outlined,
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: const Text(
                          'যাচাই সংক্রান্ত সহায়তা',
                          style: TextStyle(fontSize: 16),
                        ),
                        content: const Text(
                          'আবেদন ৪৮ ঘণ্টার বেশি সময় ধরে অপেক্ষমাণ থাকলে '
                          'support@relaxmet.com এ আপনার ইমেইল, BMDC নম্বর ও '
                          'জমার তারিখ লিখে পাঠান। টিম সরাসরি উত্তর দেবে।',
                          style: TextStyle(fontSize: 12.5, height: 1.55),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.of(context).pop(),
                            child: const Text('বুঝেছি'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Center(
                    child: Text(
                      'আবেদন জমা: ${profile.nameBn.isEmpty ? '—' : 'সংরক্ষিত'} • '
                      'Firebase অ্যাকাউন্ট সক্রিয়',
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: DoctorPalette.muted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CheckRow extends StatelessWidget {
  const _CheckRow({
    required this.label,
    required this.done,
    this.note,
  });

  final String label;
  final bool done;
  final String? note;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              color: done ? DoctorPalette.green : const Color(0xFFF1F4F2),
              shape: BoxShape.circle,
            ),
            child: Icon(
              done ? Icons.check_rounded : Icons.more_horiz_rounded,
              size: 14,
              color: done ? Colors.white : DoctorPalette.muted,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 13, color: DoctorPalette.ink),
            ),
          ),
          if (note != null)
            Text(
              note!,
              style: TextStyle(
                fontSize: 10.5,
                color: done ? DoctorPalette.muted : DoctorPalette.gold,
              ),
            ),
        ],
      ),
    );
  }
}
