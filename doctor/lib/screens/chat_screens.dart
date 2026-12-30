import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../l10n/bn_format.dart';
import '../models/appointment.dart';
import '../models/consultation.dart';
import '../models/doctor_profile.dart';
import '../services/auth_service.dart';
import '../services/doctor_repository.dart';
import '../theme.dart';
import '../widgets/app_widgets.dart';
import 'appointment_detail_screen.dart';
import 'prescription_screen.dart';

/// Chat tab: patient consultation threads plus the verified-doctor community.
class ChatListScreen extends StatefulWidget {
  const ChatListScreen({
    super.key,
    required this.profile,
    required this.repository,
  });

  final DoctorProfile profile;
  final DoctorRepository repository;

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        GradientHeader(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'চ্যাট',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'রোগীর পরামর্শ ও ডাক্তারদের কমিউনিটি',
                style: TextStyle(color: Color(0xFFBCD2E2), fontSize: 11.5),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    _tabButton(0, 'রোগীর চ্যাট'),
                    _tabButton(1, 'কমিউনিটি'),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: _tab == 0
              ? _PatientThreads(
                  profile: widget.profile,
                  repository: widget.repository,
                )
              : _CommunityView(profile: widget.profile, repository: widget.repository),
        ),
      ],
    );
  }

  Widget _tabButton(int index, String label) {
    final selected = _tab == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _tab = index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? DoctorPalette.navy : Colors.white70,
            ),
          ),
        ),
      ),
    );
  }
}

class _PatientThreads extends StatelessWidget {
  const _PatientThreads({required this.profile, required this.repository});

  final DoctorProfile profile;
  final DoctorRepository repository;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<ConsultationThread>>(
      stream: repository.watchThreads(profile.userId),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return SingleChildScrollView(
            child: ErrorState(message: dataErrorMessage(snapshot.error!)),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const LoadingState(label: 'চ্যাট লোড হচ্ছে…');
        }
        final threads = snapshot.data ?? const <ConsultationThread>[];
        if (threads.isEmpty) {
          return const SingleChildScrollView(
            child: EmptyState(
              icon: Icons.forum_outlined,
              title: 'এখনো কোনো কথোপকথন নেই',
              message: 'অ্যাপয়েন্টমেন্ট ডিটেইলস থেকে "রোগীর সাথে চ্যাট করুন" '
                  'চাপলে কথোপকথন শুরু হবে।',
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 22),
          itemCount: threads.length,
          separatorBuilder: (context, index) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final thread = threads[index];
            return AppCard(
              padding: const EdgeInsets.all(13),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ChatThreadScreen(
                    appointmentId: thread.appointmentId,
                    patientUserId: thread.patientUserId,
                    patientName: thread.patientName,
                    doctorUserId: thread.doctorUserId,
                    repository: repository,
                  ),
                ),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      InitialsAvatar(name: thread.patientName, size: 44),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    thread.patientName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: DoctorText.subtitle.copyWith(
                                      fontSize: 13.5,
                                    ),
                                  ),
                                ),
                                if (thread.updatedAt != null)
                                  Text(
                                    relativeBn(thread.updatedAt!),
                                    style: const TextStyle(
                                      fontSize: 9.5,
                                      color: DoctorPalette.muted,
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              thread.lastMessage.isEmpty
                                  ? 'কথোপকথন শুরু হয়েছে'
                                  : thread.lastMessage,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: DoctorText.caption.copyWith(fontSize: 11.5),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 9),
                  Row(
                    children: [
                      TextButton.icon(
                        onPressed: () => openAppointmentById(
                          context,
                          repository,
                          thread.appointmentId,
                        ),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          minimumSize: const Size(0, 28),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        icon: const Icon(Icons.receipt_long_outlined, size: 14),
                        label: const Text(
                          'অ্যাপয়েন্টমেন্ট',
                          style: TextStyle(fontSize: 11),
                        ),
                      ),
                      const Spacer(),
                      const Icon(
                        Icons.arrow_forward_rounded,
                        size: 15,
                        color: DoctorPalette.teal,
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _CommunityView extends StatefulWidget {
  const _CommunityView({required this.profile, required this.repository});

  final DoctorProfile profile;
  final DoctorRepository repository;

  @override
  State<_CommunityView> createState() => _CommunityViewState();
}

class _CommunityViewState extends State<_CommunityView> {
  int _channel = 0;
  final _composer = TextEditingController();
  bool _sending = false;

  String get _channelId => _channel == 0 ? 'doctors' : 'patients';

  @override
  void dispose() {
    _composer.dispose();
    super.dispose();
  }

  Future<void> _post() async {
    final body = _composer.text.trim();
    if (body.isEmpty) return;
    setState(() => _sending = true);
    try {
      await widget.repository.postCommunityMessage(
        channel: _channelId,
        authorId: widget.profile.userId,
        authorName: widget.profile.nameBn,
        specialty: widget.profile.specialtyBn,
        body: body,
      );
      _composer.clear();
    } catch (error) {
      if (!mounted) return;
      showAppSnack(context, dataErrorMessage(error), error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
          child: Row(
            children: [
              _channelChip(0, 'ডাক্তার গ্রুপ'),
              const SizedBox(width: 8),
              _channelChip(1, 'রোগী ঘোষণা'),
            ],
          ),
        ),
        Expanded(
          child: StreamBuilder<List<CommunityMessage>>(
            stream: widget.repository.watchCommunity(_channelId),
            builder: (context, snapshot) {
              final messages = snapshot.data ?? const <CommunityMessage>[];
              if (snapshot.connectionState == ConnectionState.waiting &&
                  !snapshot.hasData) {
                return const LoadingState(label: 'কমিউনিটি লোড হচ্ছে…');
              }
              if (messages.isEmpty) {
                return SingleChildScrollView(
                  child: EmptyState(
                    icon: Icons.groups_2_outlined,
                    title: _channel == 0
                        ? 'ডাক্তার গ্রুপে এখনো কোনো পোস্ট নেই'
                        : 'এখনো কোনো ঘোষণা নেই',
                    message: _channel == 0
                        ? 'সহকর্মী ডাক্তারদের সাথে অভিজ্ঞতা শেয়ার করে আলোচনা শুরু করুন।'
                        : 'RelaxMet টিম থেকে জরুরি ঘোষণা এখানে প্রকাশ করা হবে।',
                  ),
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
                itemCount: messages.length,
                separatorBuilder: (context, index) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final message = messages[index];
                  final mine = message.authorId == widget.profile.userId;
                  return AppCard(
                    padding: const EdgeInsets.all(13),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            InitialsAvatar(name: message.authorName, size: 34),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    message.authorName,
                                    style: DoctorText.subtitle.copyWith(
                                      fontSize: 12.5,
                                    ),
                                  ),
                                  if (message.specialty.isNotEmpty)
                                    Text(
                                      message.specialty,
                                      style: const TextStyle(
                                        fontSize: 10,
                                        color: DoctorPalette.muted,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            Text(
                              message.createdAt == null
                                  ? ''
                                  : relativeBn(message.createdAt!),
                              style: const TextStyle(
                                fontSize: 9.5,
                                color: DoctorPalette.muted,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 9),
                        Text(
                          message.body,
                          style: DoctorText.body.copyWith(fontSize: 12.5),
                        ),
                        if (mine)
                          const Padding(
                            padding: EdgeInsets.only(top: 6),
                            child: Text(
                              'আপনার পোস্ট',
                              style: TextStyle(
                                fontSize: 9.5,
                                color: DoctorPalette.teal,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ),
        if (_channel == 0)
          Container(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: DoctorPalette.line)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _composer,
                    minLines: 1,
                    maxLines: 4,
                    textInputAction: TextInputAction.newline,
                    decoration: InputDecoration(
                      hintText: 'গ্রুপে কিছু লিখুন…',
                      filled: true,
                      fillColor: DoctorPalette.cream,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: _sending ? null : _post,
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: const BoxDecoration(
                      gradient: DoctorPalette.mintGradient,
                      shape: BoxShape.circle,
                    ),
                    child: _sending
                        ? const Padding(
                            padding: EdgeInsets.all(13),
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(
                            Icons.send_rounded,
                            color: Colors.white,
                            size: 19,
                          ),
                  ),
                ),
              ],
            ),
          )
        else
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
            color: Colors.white,
            child: const Row(
              children: [
                Icon(Icons.campaign_outlined, size: 16, color: DoctorPalette.muted),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'ঘোষণা চ্যানেলে শুধু RelaxMet টিম পোস্ট করতে পারে।',
                    style: TextStyle(fontSize: 10.5, color: DoctorPalette.muted),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _channelChip(int index, String label) {
    final selected = _channel == index;
    return GestureDetector(
      onTap: () => setState(() => _channel = index),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? DoctorPalette.navy : Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? DoctorPalette.navy : DoctorPalette.line,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : DoctorPalette.ink,
          ),
        ),
      ),
    );
  }
}

/// One-to-one consultation thread for a single appointment.
class ChatThreadScreen extends StatefulWidget {
  const ChatThreadScreen({
    super.key,
    required this.appointmentId,
    required this.patientUserId,
    required this.patientName,
    required this.doctorUserId,
    required this.repository,
    this.appointment,
  });

  final String appointmentId;
  final String patientUserId;
  final String patientName;
  final String doctorUserId;
  final DoctorRepository repository;
  final DoctorAppointment? appointment;

  @override
  State<ChatThreadScreen> createState() => _ChatThreadScreenState();
}

class _ChatThreadScreenState extends State<ChatThreadScreen> {
  final _composer = TextEditingController();
  final _scroll = ScrollController();
  bool _sending = false;
  PlatformFile? _attachment;

  @override
  void initState() {
    super.initState();
    widget.repository.markThreadRead(widget.appointmentId).catchError((_) {});
  }

  @override
  void dispose() {
    _composer.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _pickAttachment() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png'],
      withData: true,
    );
    final file = result?.files.single;
    if (file == null) return;
    if ((file.size) > 300000) {
      if (!mounted) return;
      showAppSnack(context, 'সংযুক্তি সর্বোচ্চ ৩০০ KB হতে পারে', error: true);
      return;
    }
    setState(() => _attachment = file);
  }

  Future<void> _send() async {
    final text = _composer.text.trim();
    final attachment = _attachment;
    if (text.isEmpty && attachment == null) return;
    setState(() => _sending = true);
    try {
      final bytes = attachment?.bytes;
      await widget.repository.sendMessage(
        appointment: widget.appointment ??
            DoctorAppointment(
              id: widget.appointmentId,
              patientUserId: widget.patientUserId,
              doctorUserId: widget.doctorUserId,
              patientName: widget.patientName,
              patientContact: '',
              patientNote: '',
              scheduledAt: null,
              status: 'TIME_CONFIRMED',
              paymentStatus: 'paid',
              consultationMethod: 'online',
              feeCents: 0,
              currency: 'BDT',
              meetingUrl: null,
              doctorNote: '',
              createdAt: null,
              updatedAt: null,
            ),
        doctorUserId: widget.doctorUserId,
        doctorName: 'ডাক্তার',
        body: text,
        attachmentName: attachment == null ? '' : attachment.name,
        attachmentData: bytes == null ? '' : base64Encode(bytes),
        attachmentType: attachment == null
            ? ''
            : (attachment.extension == 'pdf'
                  ? 'application/pdf'
                  : 'image/${attachment.extension ?? 'jpeg'}'),
      );
      _composer.clear();
      setState(() {
        _attachment = null;
        _sending = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          _scroll.animateTo(
            _scroll.position.maxScrollExtent + 80,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
          );
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _sending = false);
      showAppSnack(context, dataErrorMessage(error), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final appointment = widget.appointment;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: DoctorPalette.navy,
        foregroundColor: Colors.white,
        titleSpacing: 0,
        title: Row(
          children: [
            InitialsAvatar(
              name: widget.patientName,
              size: 34,
              background: Colors.white.withValues(alpha: 0.14),
              foreground: DoctorPalette.mintBright,
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.patientName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    appointment?.statusLabel ?? 'কনসালটেশন চ্যাট',
                    style: const TextStyle(
                      color: Color(0xFFBCD2E2),
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'অ্যাপয়েন্টমেন্ট',
            onPressed: () => openAppointmentById(
              context,
              widget.repository,
              widget.appointmentId,
            ),
            icon: const Icon(Icons.receipt_long_outlined, size: 20),
          ),
        ],
      ),
      body: Column(
        children: [
          _QuickActions(
            appointment: appointment,
            repository: widget.repository,
            onInsert: (text) => _composer.text = text,
          ),
          Expanded(
            child: StreamBuilder<List<ConsultationMessage>>(
              stream: widget.repository.watchMessages(widget.appointmentId),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return ErrorState(
                    message: dataErrorMessage(snapshot.error!),
                  );
                }
                final messages = snapshot.data ?? const <ConsultationMessage>[];
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const LoadingState(label: 'বার্তা লোড হচ্ছে…');
                }
                if (messages.isEmpty) {
                  return ListView(
                    children: const [
                      EmptyState(
                        icon: Icons.waving_hand_outlined,
                        title: 'কথোপকথন শুরু করুন',
                        message: 'প্রথম বার্তাটি পাঠালেই রোগী অ্যাপে কথোপকথন দেখা যাবে।',
                      ),
                    ],
                  );
                }
                return ListView.builder(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final message = messages[index];
                    return _Bubble(message: message);
                  },
                );
              },
            ),
          ),
          _Composer(
            controller: _composer,
            attachment: _attachment,
            sending: _sending,
            onAttach: _pickAttachment,
            onRemoveAttachment: () => setState(() => _attachment = null),
            onSend: _send,
          ),
        ],
      ),
    );
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions({
    required this.appointment,
    required this.repository,
    required this.onInsert,
  });

  final DoctorAppointment? appointment;
  final DoctorRepository repository;
  final ValueChanged<String> onInsert;

  @override
  Widget build(BuildContext context) {
    final items = <(IconData, String, VoidCallback)>[
      (
        Icons.article_outlined,
        'প্রেসক্রিপশন',
        () {
          if (appointment == null) {
            onInsert('প্রেসক্রিপশন শীঘ্রই পাঠানো হবে।');
            return;
          }
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => PrescriptionEditorScreen(
                appointment: appointment!,
                repository: repository,
              ),
            ),
          );
        },
      ),
      (
        Icons.videocam_outlined,
        'Google Meet',
        () {
          final url = appointment?.meetingUrl;
          if (url == null || url.isEmpty) {
            onInsert('ভিডিও কলের লিংক শীঘ্রই শেয়ার করা হবে।');
            return;
          }
          onInsert(url);
        },
      ),
      (
        Icons.schedule_outlined,
        'সময় জানান',
        () => onInsert('আপনার অ্যাপয়েন্টমেন্টের সময় নিয়ে নিশ্চিত করছি।'),
      ),
      (
        Icons.medication_outlined,
        'ঔষধের তালিকা',
        () => onInsert('ঔষধের তালিকা: '),
      ),
    ];
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
      color: Colors.white,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final item in items) ...[
              GestureDetector(
                onTap: item.$3,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 7,
                  ),
                  margin: const EdgeInsets.only(right: 8),
                  decoration: BoxDecoration(
                    color: DoctorPalette.mintSoft,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    children: [
                      Icon(item.$1, size: 13, color: DoctorPalette.teal),
                      const SizedBox(width: 5),
                      Text(
                        item.$2,
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: DoctorPalette.teal,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message});

  final ConsultationMessage message;

  @override
  Widget build(BuildContext context) {
    final mine = message.isDoctor;
    final time = message.createdAt == null
        ? ''
        : formatTimeBn(message.createdAt!);
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.74,
        ),
        child: Column(
          crossAxisAlignment: mine
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
              decoration: BoxDecoration(
                gradient: mine ? DoctorPalette.mintGradient : null,
                color: mine ? null : Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(15),
                  topRight: const Radius.circular(15),
                  bottomLeft: Radius.circular(mine ? 15 : 4),
                  bottomRight: Radius.circular(mine ? 4 : 15),
                ),
                border: mine ? null : Border.all(color: DoctorPalette.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (message.hasAttachment) ...[
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          message.attachmentType == 'application/pdf'
                              ? Icons.picture_as_pdf_outlined
                              : Icons.image_outlined,
                          size: 16,
                          color: mine ? Colors.white : DoctorPalette.teal,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            message.attachmentName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: mine ? Colors.white : DoctorPalette.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (message.body.isNotEmpty) const SizedBox(height: 6),
                  ],
                  if (message.body.isNotEmpty)
                    Text(
                      message.body,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.45,
                        color: mine ? Colors.white : DoctorPalette.ink,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 3),
            Text(
              time,
              style: const TextStyle(
                fontSize: 9,
                color: DoctorPalette.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.attachment,
    required this.sending,
    required this.onAttach,
    required this.onRemoveAttachment,
    required this.onSend,
  });

  final TextEditingController controller;
  final PlatformFile? attachment;
  final bool sending;
  final VoidCallback onAttach;
  final VoidCallback onRemoveAttachment;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: DoctorPalette.line)),
      ),
      padding: EdgeInsets.fromLTRB(
        12,
        8,
        12,
        8 + MediaQuery.of(context).padding.bottom * 0.4,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (attachment != null)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: DoctorPalette.mintSoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.attach_file_rounded,
                    size: 14,
                    color: DoctorPalette.teal,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      attachment!.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        color: DoctorPalette.teal,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: onRemoveAttachment,
                    child: const Icon(
                      Icons.close_rounded,
                      size: 15,
                      color: DoctorPalette.teal,
                    ),
                  ),
                ],
              ),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              IconButton(
                onPressed: onAttach,
                icon: const Icon(
                  Icons.attach_file_rounded,
                  color: DoctorPalette.muted,
                  size: 20,
                ),
              ),
              Expanded(
                child: TextField(
                  controller: controller,
                  minLines: 1,
                  maxLines: 4,
                  textInputAction: TextInputAction.newline,
                  decoration: InputDecoration(
                    hintText: 'বার্তা লিখুন…',
                    filled: true,
                    fillColor: DoctorPalette.cream,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(22),
                      borderSide: BorderSide.none,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(22),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: sending ? null : onSend,
                child: Container(
                  width: 42,
                  height: 42,
                  decoration: const BoxDecoration(
                    gradient: DoctorPalette.mintGradient,
                    shape: BoxShape.circle,
                  ),
                  child: sending
                      ? const Padding(
                          padding: EdgeInsets.all(12),
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(
                          Icons.send_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
