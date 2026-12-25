import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../data/audio_catalog.dart';
import '../data/audio_controller.dart';
import '../data/chat_dictation.dart';
import '../data/companion_controller.dart';
import '../widgets/app_ui.dart';
import 'audio_player_screen.dart';
import 'voice_call_screen.dart';

class CompanionScreen extends StatefulWidget {
  const CompanionScreen({super.key});

  @override
  State<CompanionScreen> createState() => _CompanionScreenState();
}

class _CompanionScreenState extends State<CompanionScreen> {
  final _input = TextEditingController();
  final _inputFocus = FocusNode();
  final _scroll = ScrollController();
  bool _keyboardOpen = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final open = MediaQuery.viewInsetsOf(context).bottom > 0;
    if (open && !_keyboardOpen) {
      // Keep the newest message visible when the keyboard pushes the composer up.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _scrollToEnd();
      });
    }
    _keyboardOpen = open;
  }

  @override
  void dispose() {
    _input.dispose();
    _inputFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  bool get _bengali => Localizations.localeOf(context).languageCode == 'bn';

  Future<void> _send(CompanionController controller, String raw) async {
    final text = raw.trim();
    if (text.isEmpty || controller.isSending) return;
    // Keep the typed draft until the message is actually accepted, so a failed
    // or refused send never loses what the user wrote.
    final draft = _input.text;
    final hadFocus = _inputFocus.hasFocus;
    if (draft.trim() == text) _input.clear();
    try {
      await controller.send(text, bengali: _bengali);
    } catch (_) {
      if (mounted && _input.text.isEmpty) _input.text = draft;
      return;
    }
    if (!mounted) return;
    if (hadFocus && !_inputFocus.hasFocus) _inputFocus.requestFocus();
    if (controller.persistenceFailed) _showPersistenceWarning();
    _scrollToEnd();
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
    });
  }

  void _showPersistenceWarning() {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            _bengali ? 'চ্যাট চালু আছে, তবে এই ডিভাইসে সংরক্ষণ করা যায়নি।' : 'Chat is available, but it could not be saved on this device.',
          ),
        ),
      );
  }

  Future<void> _call(String number) async {
    final messenger = ScaffoldMessenger.of(context);
    final bengali = _bengali;
    try {
      final opened = await launchUrl(Uri(scheme: 'tel', path: number));
      if (!mounted || opened) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            bengali
                ? 'এই ডিভাইসে কল অ্যাপ খোলা যায়নি। নম্বরটি লিখে রাখুন: $number'
                : 'Could not open the phone app. Note the number: $number',
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            bengali
                ? 'কল অ্যাপ খোলা যায়নি। নম্বরটি লিখে রাখুন: $number'
                : 'Could not open the phone app. Note the number: $number',
          ),
        ),
      );
    }
  }

  Future<void> _newConversation(CompanionController controller) async {
    if (controller.isSending) return;
    if (controller.isEmpty) {
      await controller.startNewConversation();
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(_bengali ? 'নতুন কথোপকথন?' : 'Start a new conversation?'),
        content: Text(
          controller.activeConversationId.isEmpty
              ? context.tr(
                  'এই অফলাইন চ্যাটটি বর্তমান ভিউ থেকে সরে যাবে।',
                  'The current offline chat will be removed from this view.',
                )
              : context.tr(
                  'বর্তমান কথোপকথন ইতিহাসে সংরক্ষিত থাকবে।',
                  'Your current conversation will remain available in history.',
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(_bengali ? 'বাতিল' : 'Cancel'),
          ),
          FilledButton(
            key: const Key('companion-new-confirm'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(_bengali ? 'নতুন চ্যাট' : 'New chat'),
          ),
        ],
      ),
    );
    if (confirmed == true) await controller.startNewConversation();
  }

  Future<void> _confirmClear(CompanionController controller) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          _bengali ? 'এই চ্যাট মুছবেন?' : 'Delete this conversation?',
        ),
        content: Text(
          _bengali
              ? 'এই ডিভাইস এবং সংযুক্ত ব্যক্তিগত ক্লাউড ইতিহাস থেকে বর্তমান কথোপকথন মুছে যাবে।'
              : 'The current conversation will be deleted from this device and its private cloud history.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(_bengali ? 'বাতিল' : 'Cancel'),
          ),
          FilledButton(
            key: const Key('companion-clear-confirm'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.coral,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(_bengali ? 'মুছে ফেলুন' : 'Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await controller.clearHistory();
    if (mounted && controller.persistenceFailed) _showPersistenceWarning();
  }

  Future<void> _showHistory(CompanionController controller) async {
    unawaited(controller.refreshHistory());
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.navy,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => ChangeNotifierProvider<CompanionController>.value(
        value: controller,
        child: const _ConversationHistorySheet(),
      ),
    );
  }

  Future<void> _showPrivacy(CompanionController controller) async {
    final bengali = _bengali;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(bengali ? 'AI ও গোপনীয়তা' : 'AI & privacy'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                bengali
                    ? 'ক্লাউড AI চালু থাকলে আপনার বার্তা RelaxMet সার্ভারের মাধ্যমে Gemini-তে যায় এবং শুধু আপনার নিজের ব্যক্তিগত কথোপকথনে সংরক্ষিত থাকে, যাতে পরবর্তী উত্তরে প্রসঙ্গ মনে রাখা যায়। বন্ধ করলে ক্লাউড ব্যবহার ও স্মৃতি বন্ধ হবে; অফলাইন সহায়ক কাজ করবে।'
                    : 'With cloud AI on, your messages pass through the RelaxMet server to Gemini and are saved only in your own private conversation so the companion can remember context. Turning it off stops cloud usage and memory; the offline guide keeps working.',
                style: const TextStyle(fontSize: 12.5, height: 1.5),
              ),
              const SizedBox(height: 10),
              SwitchListTile(
                key: const Key('companion-memory-consent'),
                contentPadding: EdgeInsets.zero,
                value: controller.cloudConsent,
                title: Text(
                  bengali
                      ? 'ক্লাউড AI ও স্মৃতি অনুমোদন'
                      : 'Allow cloud AI and memory',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  bengali
                      ? 'শুধু আপনার অ্যাকাউন্ট এই ইতিহাস পড়তে পারে।'
                      : 'Only your account can read this history.',
                  style: const TextStyle(fontSize: 11, height: 1.4),
                ),
                onChanged: (value) async {
                  if (value) {
                    await controller.grantCloudConsent();
                  } else {
                    await controller.revokeCloudConsent();
                  }
                  if (dialogContext.mounted) setDialogState(() {});
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(bengali ? 'বন্ধ করুন' : 'Close'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<CompanionController>();
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    return Scaffold(
      key: const Key('companion-screen'),
      appBar: AppBar(
        toolbarHeight: 72,
        titleSpacing: 16,
        title: Row(
          children: [
            const _AiAvatar(size: 42),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'RelaxMet AI',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 17, letterSpacing: -0.2),
                  ),
                  const SizedBox(height: 4),
                  _AvailabilityPill(status: controller.availability),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            key: const Key('companion-voice-call'),
            tooltip: controller.canUseVoice
                ? context.tr('AI ভয়েস কল', 'Start AI voice call')
                : context.tr(
                    'AI ভয়েস এখন উপলব্ধ নয়',
                    'AI voice is currently unavailable',
                  ),
            onPressed: controller.canUseVoice
                ? () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          VoiceCallScreen(service: controller.aiService),
                    ),
                  )
                : null,
            icon: const Icon(Icons.headset_mic_outlined),
          ),
          PopupMenuButton<String>(
            tooltip: context.tr('চ্যাট বিকল্প', 'Conversation options'),
            enabled: !controller.isSending,
            onSelected: (value) {
              if (value == 'new') {
                _newConversation(controller);
              } else if (value == 'history') {
                _showHistory(controller);
              } else if (value == 'delete') {
                _confirmClear(controller);
              } else if (value == 'privacy') {
                _showPrivacy(controller);
              }
            },
            itemBuilder: (_) => [
              if (controller.hasRemoteService)
                PopupMenuItem(
                  value: 'history',
                  child: ListTile(
                    key: const Key('companion-history'),
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.history_rounded),
                    title: Text(
                      context.tr('কথোপকথনের ইতিহাস', 'Conversation history'),
                    ),
                  ),
                ),
              PopupMenuItem(
                value: 'new',
                child: ListTile(
                  key: const Key('companion-new'),
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.add_comment_outlined),
                  title: Text(context.tr('নতুন কথোপকথন', 'New conversation')),
                ),
              ),
              if (!controller.isEmpty)
                PopupMenuItem(
                  value: 'delete',
                  child: ListTile(
                    key: const Key('companion-clear'),
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.delete_outline_rounded),
                    title: Text(
                      context.tr('চ্যাট মুছুন', 'Delete conversation'),
                    ),
                  ),
                ),
              if (controller.hasRemoteService)
                PopupMenuItem(
                  value: 'privacy',
                  child: ListTile(
                    key: const Key('companion-privacy'),
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.privacy_tip_outlined),
                    title: Text(context.tr('AI ও গোপনীয়তা', 'AI & privacy')),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 2),
        ],
      ),
      body: controller.isLoading
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: Column(
                    children: [
                      if (!keyboardOpen)
                        _AvailabilityBanner(controller: controller),
                      if (controller.hasCrisisWarning)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                          child: _CrisisCard(onCall: () => _call('999')),
                        ),
                      Expanded(
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 180),
                          child: controller.isEmpty
                              ? _WelcomeView(
                                  key: const ValueKey('welcome'),
                                  bengali: _bengali,
                                  onPick: (text) => _send(controller, text),
                                )
                              : _MessageList(
                                  key: const ValueKey('messages'),
                                  controller: controller,
                                  scroll: _scroll,
                                ),
                        ),
                      ),
                      if (!controller.isEmpty && !controller.isSending)
                        _SuggestionBar(
                          onPick: (text) => _send(controller, text),
                        ),
                      if (controller.audioRecommendationsEnabled &&
                          (controller.recommendedAudioId != null ||
                              controller.recommendedAudioCategory != null) &&
                          !controller.isSending)
                        _AudioRecommendation(
                          trackId: controller.recommendedAudioId,
                          categoryName: controller.recommendedAudioCategory,
                        ),
                      RepaintBoundary(
                        child: _Composer(
                          controller: _input,
                          focusNode: _inputFocus,
                          sending: controller.isSending,
                          onSend: () => _send(controller, _input.text),
                        ),
                      ),
                      if (!keyboardOpen)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                          child: Text(
                            controller.hasRemoteService
                                ? context.tr(
                                    'এটি রোগ নির্ণয় বা থেরাপির বিকল্প নয়। ক্লাউড উত্তর আপনার ব্যক্তিগত ইতিহাসে থাকে; অফলাইন নির্দেশনা ডিভাইসে তৈরি হয়।',
                                    'Not a diagnosis or a replacement for therapy. Cloud replies use your private history; offline guidance is prepared on this device.',
                                  )
                                : context.tr(
                                    'এটি রোগ নির্ণয় বা থেরাপির বিকল্প নয়। চ্যাট শুধু এই ডিভাইসে সংরক্ষিত থাকে।',
                                    'Not a diagnosis or a replacement for therapy. Chats are stored only on this device.',
                                  ),
                            key: const Key('companion-disclaimer'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 10.5,
                              height: 1.4,
                              color: AppColors.muted,
                            ),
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

class _AiAvatar extends StatelessWidget {
  const _AiAvatar({this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          colors: [
            AppColors.cyan.withValues(alpha: 0.85),
            AppColors.cyan.withValues(alpha: 0.16),
          ],
        ),
      ),
      child: ClipOval(
        child: Image.asset(
          'assets/images/companion_robot.jpg',
          fit: BoxFit.cover,
        ),
      ),
    );
  }
}

class _AvailabilityPill extends StatelessWidget {
  const _AvailabilityPill({required this.status});

  final CompanionAvailability status;

  @override
  Widget build(BuildContext context) {
    final available = status == CompanionAvailability.available;
    return StatusPill(
      label: switch (status) {
        CompanionAvailability.checking => context.tr(
          'যাচাই হচ্ছে…',
          'Checking…',
        ),
        CompanionAvailability.available => context.tr(
          'AI উপলব্ধ',
          'AI available',
        ),
        CompanionAvailability.maintenance => context.tr(
          'রক্ষণাবেক্ষণ',
          'Maintenance',
        ),
        CompanionAvailability.consentRequired => context.tr(
          'অনুমতি প্রয়োজন',
          'Permission needed',
        ),
        CompanionAvailability.offlineOnly => context.tr(
          'অফলাইন সহায়ক',
          'Offline guide',
        ),
        _ => context.tr('অফলাইন ফলব্যাক', 'Offline fallback'),
      },
      icon: available ? Icons.cloud_done_outlined : Icons.cloud_off_rounded,
      color: available ? AppColors.cyan : AppColors.muted,
    );
  }
}

class _AvailabilityBanner extends StatelessWidget {
  const _AvailabilityBanner({required this.controller});

  final CompanionController controller;

  @override
  Widget build(BuildContext context) {
    final status = controller.availability;
    final available = status == CompanionAvailability.available;
    final copy = switch (status) {
      CompanionAvailability.checking => context.tr(
        'নিরাপদ AI সংযোগ যাচাই করা হচ্ছে…',
        'Checking the secure AI connection…',
      ),
      CompanionAvailability.available => context.tr(
        'নিরাপদ সংযোগ · উত্তর Gemini AI থেকে',
        'Securely connected · answers from Gemini AI',
      ),
      CompanionAvailability.setupRequired => context.tr(
        'ক্লাউড AI কনফিগার করা হয়নি। অফলাইন সহায়ক সক্রিয় আছে।',
        'Cloud AI is not configured. The offline guide is active.',
      ),
      CompanionAvailability.disabled => context.tr(
        'অ্যাডমিন ক্লাউড AI বন্ধ রেখেছেন। অফলাইন সহায়ক সক্রিয় আছে।',
        'Cloud AI is disabled by the administrator. The offline guide is active.',
      ),
      CompanionAvailability.consentRequired => context.tr(
        'Gemini উত্তর পেতে অনুমতি দিন। আপনার কথোপকথন শুধু আপনার অ্যাকাউন্টে সংরক্ষিত হবে।',
        'Allow cloud AI to use Gemini. Conversations stay in your own account only.',
      ),
      CompanionAvailability.maintenance => context.tr(
        'AI রক্ষণাবেক্ষণে আছে। আপাতত অফলাইন সহায়ক ব্যবহার করুন।',
        'AI is under maintenance. You can use the offline guide meanwhile.',
      ),
      CompanionAvailability.unavailable => context.tr(
        'ক্লাউড AI পাওয়া যাচ্ছে না। অফলাইন সহায়ক সক্রিয় আছে।',
        'Cloud AI is unavailable. The offline guide is active.',
      ),
      CompanionAvailability.offlineOnly => context.tr(
        'অফলাইন সহায়ক — প্রস্তুত ওয়েলনেস নির্দেশনা, লাইভ AI নয়।',
        'Offline guide — prepared wellness prompts, not a live AI.',
      ),
    };
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.card.withValues(alpha: 0.76),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: (available ? AppColors.cyan : AppColors.line).withValues(
            alpha: 0.5,
          ),
        ),
      ),
      child: Row(
        children: [
          Icon(
            available ? Icons.lock_outline_rounded : Icons.shield_outlined,
            size: 17,
            color: available ? AppColors.cyan : AppColors.muted,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              copy,
              key: const Key('companion-demo-banner'),
              style: const TextStyle(
                fontSize: 11,
                height: 1.4,
                color: AppColors.muted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (status == CompanionAvailability.consentRequired)
            FilledButton.tonal(
              key: const Key('companion-allow-cloud-ai'),
              style: FilledButton.styleFrom(
                visualDensity: VisualDensity.compact,
                minimumSize: const Size(0, 34),
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              onPressed: controller.grantCloudConsent,
              child: Text(
                context.tr('অনুমতি দিন', 'Allow'),
                style: const TextStyle(fontSize: 11.5),
              ),
            ),
          if (controller.hasRemoteService &&
              status != CompanionAvailability.checking &&
              status != CompanionAvailability.consentRequired) ...[
            const SizedBox(width: 4),
            IconButton(
              key: const Key('companion-retry-connection'),
              visualDensity: VisualDensity.compact,
              tooltip: context.tr('সংযোগ আবার যাচাই', 'Check connection again'),
              onPressed: controller.refreshAvailability,
              icon: const Icon(Icons.refresh_rounded, size: 17),
            ),
          ],
        ],
      ),
    );
  }
}

class _MessageList extends StatelessWidget {
  const _MessageList({
    super.key,
    required this.controller,
    required this.scroll,
  });

  final CompanionController controller;
  final ScrollController scroll;

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      controller: scroll,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      itemCount: controller.messages.length + (controller.isSending ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == controller.messages.length)
          return const _ThinkingIndicator();
        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: _MessageBubble(message: controller.messages[index]),
        );
      },
    );
  }
}

class _ThinkingIndicator extends StatelessWidget {
  const _ThinkingIndicator();

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: const Key('companion-thinking'),
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        children: [
          const _AiAvatar(size: 28),
          const SizedBox(width: 9),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(17),
              border: const Border.fromBorderSide(
                BorderSide(color: AppColors.line),
              ),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox.square(
                  dimension: 15,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                SizedBox(width: 9),
                Text(
                  'RelaxMet AI is thinking…',
                  style: TextStyle(color: AppColors.muted, fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ConversationHistorySheet extends StatelessWidget {
  const _ConversationHistorySheet();

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<CompanionController>();
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.72,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr('কথোপকথনের ইতিহাস', 'Conversation history'),
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    context.tr(
                      'শুধু আপনার সাইন-ইন করা ব্যক্তিগত AI কথোপকথন।',
                      'Only your authenticated private AI conversations.',
                    ),
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            Flexible(
              child:
                  controller.isHistoryLoading &&
                      controller.conversations.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(32),
                        child: CircularProgressIndicator(),
                      ),
                    )
                  : controller.conversations.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(28),
                        child: Text(
                          context.tr(
                            'এখনো কোনো ক্লাউড কথোপকথন নেই।',
                            'No cloud conversations yet.',
                          ),
                          style: const TextStyle(color: AppColors.muted),
                        ),
                      ),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      itemCount: controller.conversations.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final conversation = controller.conversations[index];
                        final selected =
                            conversation.id == controller.activeConversationId;
                        return ListTile(
                          key: Key('companion-history-${conversation.id}'),
                          leading: Icon(
                            selected
                                ? Icons.chat_bubble_rounded
                                : Icons.chat_bubble_outline_rounded,
                            color: selected ? AppColors.cyan : AppColors.muted,
                          ),
                          title: Text(
                            conversation.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: conversation.lastMessageAt == null
                              ? null
                              : Text(clockTime(conversation.lastMessageAt!)),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () async {
                            await controller.openConversation(conversation.id);
                            if (context.mounted) Navigator.of(context).pop();
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WelcomeView extends StatelessWidget {
  const _WelcomeView({super.key, required this.bengali, required this.onPick});

  final bool bengali;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final suggestions = bengali ? _suggestionsBn : _suggestionsEn;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 30, 20, 20),
      children: [
        const Center(child: _AiAvatar(size: 78)),
        const SizedBox(height: 18),
        Text(
          'RELAXMET AI',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.tealDark.withValues(alpha: 0.9),
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 2.2,
          ),
        ),
        const SizedBox(height: 9),
        Text(
          context.tr(
            'মনের কথা বলার এক শান্ত জায়গা',
            'A calm space for what’s on your mind',
          ),
          key: const Key('companion-welcome'),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall
              ?.copyWith(fontSize: 25, letterSpacing: -0.45, height: 1.25),
        ),
        const SizedBox(height: 10),
        Text(
          context.tr(
            'আজ কেমন লাগছে? যা মনে আসে লিখুন — বিচার ছাড়া শোনা হবে।',
            'How are you feeling today? Write whatever comes to mind — without judgement.',
          ),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 26),
        SectionHeading(
          title: context.tr('এভাবে শুরু করতে পারেন', 'You could start here'),
        ),
        const SizedBox(height: 10),
        for (final suggestion in suggestions)
          Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: _SuggestionTile(
              label: suggestion,
              onTap: () => onPick(suggestion),
            ),
          ),
      ],
    );
  }
}

class _SuggestionTile extends StatelessWidget {
  const _SuggestionTile({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.line),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Row(
            children: [
              const Icon(
                Icons.format_quote_rounded,
                size: 18,
                color: AppColors.teal,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const Icon(
                Icons.arrow_forward_rounded,
                size: 17,
                color: AppColors.muted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SuggestionBar extends StatelessWidget {
  const _SuggestionBar({required this.onPick});

  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final bengali = Localizations.localeOf(context).languageCode == 'bn';
    final suggestions = bengali ? _suggestionsBn : _suggestionsEn;
    return SizedBox(
      height: 42,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: suggestions.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) => ActionChip(
          label: Text(
            suggestions[index],
            style: const TextStyle(fontSize: 11.5, color: AppColors.ink),
          ),
          onPressed: () => onPick(suggestions[index]),
          backgroundColor: AppColors.card,
          side: const BorderSide(color: AppColors.line),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
        ),
      ),
    );
  }
}

class _AudioRecommendation extends StatelessWidget {
  const _AudioRecommendation({
    required this.trackId,
    required this.categoryName,
  });

  /// A real track id chosen by the backend from the published free catalog.
  final String? trackId;

  /// Offline fallback only; resolved to a real track in the local library.
  final String? categoryName;

  AudioTrack? _resolve(AudioController audio) {
    final id = trackId;
    if (id != null && id.isNotEmpty) {
      // A deleted or unpublished track simply disappears from the suggestion.
      return audio.trackById(id);
    }
    final name = categoryName;
    if (name == null) return null;
    for (final category in AudioCategory.values) {
      if (category.name != name) continue;
      for (final track in audio.tracks) {
        if (track.category == category) return track;
      }
    }
    return null;
  }

  Future<void> _play(
    BuildContext context,
    AudioController audio,
    AudioTrack track,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final started = await audio.select(track);
    final notice = audio.notice;
    if (notice != null) audio.clearNotice();
    if (started) {
      await navigator.push(
        MaterialPageRoute<void>(builder: (_) => const AudioPlayerScreen()),
      );
      return;
    }
    if (notice != null) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(notice)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final audio = context.watch<AudioController>();
    final track = _resolve(audio);
    if (track == null) return const SizedBox.shrink();
    final bengali = Localizations.localeOf(context).languageCode == 'bn';
    final playable = audio.canPlay(track);
    final details = [
      categoryLabel(track.category, bengali),
      durationLabel(track.duration),
      if (!playable) context.tr('প্রিমিয়াম', 'Premium'),
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
      child: Material(
        color: AppColors.tealSoft,
        borderRadius: BorderRadius.circular(16),
        child: ListTile(
          key: const Key('companion-audio-recommendation'),
          dense: true,
          leading: Icon(
            playable ? Icons.headphones_outlined : Icons.lock_outline_rounded,
            color: playable ? AppColors.tealDark : AppColors.muted,
          ),
          title: Text(
            track.title(bengali),
            key: const Key('companion-audio-title'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: Text(
            playable
                ? '${context.tr('শুনতে চান?', 'Listen now')} · $details'
                : '${context.tr('এখন আনলক করা নেই', 'Not unlocked yet')} · $details',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: Icon(
            playable
                ? Icons.play_circle_outline_rounded
                : Icons.lock_outline_rounded,
            color: playable ? AppColors.cyan : AppColors.muted,
            size: 20,
          ),
          onTap: () => _play(context, audio, track),
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message});

  final CompanionMessage message;

  @override
  Widget build(BuildContext context) {
    final isUser = message.isUser;
    final color = isUser
        ? AppColors.tealSoft
        : message.crisis
        ? AppColors.roseSoft
        : AppColors.surface;
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width > 640
              ? 560
              : MediaQuery.sizeOf(context).width * 0.84,
        ),
        child: Column(
          crossAxisAlignment: isUser
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          children: [
            if (!isUser)
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 5),
                child: Text(
                  message.offline
                      ? context.tr('অফলাইন সহায়ক', 'Offline guide')
                      : 'RelaxMet AI',
                  style: TextStyle(
                    color: message.offline ? AppColors.muted : AppColors.cyan,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(19),
                  topRight: const Radius.circular(19),
                  bottomLeft: Radius.circular(isUser ? 19 : 6),
                  bottomRight: Radius.circular(isUser ? 6 : 19),
                ),
                border: isUser
                    ? null
                    : Border.all(
                        color: message.crisis
                            ? AppColors.coral.withValues(alpha: 0.5)
                            : AppColors.line.withValues(alpha: 0.8),
                      ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (message.crisis) ...[
                    Row(
                      children: [
                        const Icon(
                          Icons.health_and_safety_outlined,
                          size: 15,
                          color: AppColors.coral,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          context.tr('জরুরি নির্দেশনা', 'Emergency guidance'),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: AppColors.coral,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                  ],
                  Text(
                    message.text,
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: 13.5,
                      height: 1.6,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Text(
              clockTime(message.createdAt),
              style: const TextStyle(fontSize: 9.5, color: AppColors.muted),
            ),
          ],
        ),
      ),
    );
  }
}

class _Composer extends StatefulWidget {
  const _Composer({
    required this.controller,
    required this.focusNode,
    required this.sending,
    required this.onSend,
    this.dictation,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool sending;
  final VoidCallback onSend;

  /// Injected by tests; production creates its own dictation controller.
  final ChatDictation? dictation;

  @override
  State<_Composer> createState() => _ComposerState();
}

class _ComposerState extends State<_Composer> {
  late final ChatDictation _dictation = widget.dictation ?? ChatDictation();
  String _prefix = '';
  String _suffix = '';

  @override
  void initState() {
    super.initState();
    _dictation.addListener(_onDictationChanged);
  }

  @override
  void dispose() {
    _dictation.removeListener(_onDictationChanged);
    if (widget.dictation == null) _dictation.dispose();
    super.dispose();
  }

  bool get _bengali => Localizations.localeOf(context).languageCode == 'bn';

  void _onDictationChanged() {
    final dictation = _dictation;
    if (dictation.partial.isNotEmpty) _applyDictation(dictation.partial);
    if (dictation.error != null && dictation.error != 'noSpeech') {
      _restoreDraft();
      final message = switch (dictation.error) {
        'micDenied' => context.tr(
          'মাইকের অনুমতি পাওয়া যায়নি। ফোনের সেটিংস থেকে মাইক অনুমতি দিন।',
          'Microphone permission was not granted. Allow it in phone settings.',
        ),
        'unavailable' => context.tr(
          'ভয়েস চিনতে পারেনি (নেটওয়ার্ক সমস্যা)। আবার চেষ্টা করুন।',
          'Speech recognition is unavailable right now. Please try again.',
        ),
        _ => context.tr(
          'এই ডিভাইসে ভয়েস ইনপুট চালু করা গেল না।',
          'Voice input could not start on this device.',
        ),
      };
      dictation.clearError();
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(message)));
      }
    }
    if (mounted) setState(() {});
  }

  void _applyDictation(String spoken) {
    final value = '$_prefix$spoken$_suffix';
    widget.controller.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: (_prefix + spoken).length),
    );
  }

  void _restoreDraft() {
    final value = '$_prefix$_suffix';
    widget.controller.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: _prefix.length),
    );
  }

  Future<void> _toggleDictation() async {
    if (_dictation.isListening) {
      await _dictation.stop();
      return;
    }
    final text = widget.controller.text;
    final selection = widget.controller.selection;
    final start = selection.start < 0 ? text.length : selection.start;
    final end = selection.end < 0 ? text.length : selection.end;
    _prefix = text.substring(0, start.clamp(0, text.length));
    _suffix = text.substring(end.clamp(0, text.length));
    widget.focusNode.requestFocus();
    final started = await _dictation.start(
      bengali: _bengali,
      onText: _applyDictation,
    );
    if (!started && mounted) _restoreDraft();
  }

  @override
  Widget build(BuildContext context) {
    final listening = _dictation.isListening;
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 10, 12, 10),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.98),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: const Border(top: BorderSide(color: AppColors.line)),
        boxShadow: AppShadows.soft,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          IconButton(
            key: const Key('companion-dictate'),
            tooltip: listening
                ? context.tr('ভয়েস বন্ধ করুন', 'Stop dictation')
                : context.tr('বাংলায় বলে লিখুন', 'Dictate in Bangla'),
            onPressed: _toggleDictation,
            icon: Icon(
              listening ? Icons.stop_circle_rounded : Icons.mic_rounded,
            ),
            style: IconButton.styleFrom(
              backgroundColor: listening
                  ? AppColors.roseSoft
                  : AppColors.tealSoft,
              foregroundColor: listening ? AppColors.coral : AppColors.tealDark,
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            // Tapping anywhere in the box focuses the field, so the keyboard
            // opens even when the tap lands on the padding around the text.
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: widget.focusNode.requestFocus,
              child: TextField(
                key: const Key('companion-input'),
                controller: widget.controller,
                focusNode: widget.focusNode,
                enabled: true,
                readOnly: false,
                enableInteractiveSelection: true,
                keyboardType: TextInputType.multiline,
                textInputAction: TextInputAction.newline,
                textCapitalization: TextCapitalization.sentences,
                minLines: 1,
                maxLines: 5,
                maxLength: 4000,
                // Keeps the caret clear of the keyboard while it is open.
                scrollPadding: const EdgeInsets.only(bottom: 32),
                buildCounter: (
                  _, {
                  required currentLength,
                  required isFocused,
                  maxLength,
                }) => null,
                style: const TextStyle(color: AppColors.ink, fontSize: 13.5),
                cursorColor: AppColors.teal,
                decoration: InputDecoration(
                  hintText: context.tr(
                    'আপনার মনের কথা খুলে লিখুন...',
                    'Write what is on your mind...',
                  ),
                  hintStyle: const TextStyle(
                    color: AppColors.faint,
                    fontSize: 13,
                  ),
                  fillColor: AppColors.surfaceAlt,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: const BorderSide(color: AppColors.line),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: const BorderSide(color: AppColors.line),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: const BorderSide(
                      color: AppColors.teal,
                      width: 1.5,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 9),
          SizedBox.square(
            dimension: 50,
            child: ValueListenableBuilder<TextEditingValue>(
              valueListenable: widget.controller,
              builder: (context, value, _) {
                final canSend = value.text.trim().isNotEmpty && !widget.sending;
                return FilledButton(
                  key: const Key('companion-send'),
                  onPressed: canSend ? widget.onSend : null,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.teal,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: AppColors.softFill,
                    disabledForegroundColor: AppColors.faint,
                    minimumSize: Size.zero,
                    padding: EdgeInsets.zero,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: widget.sending
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.arrow_upward_rounded, size: 21),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _CrisisCard extends StatelessWidget {
  const _CrisisCard({required this.onCall});

  final VoidCallback onCall;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('companion-crisis-card'),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AppColors.coral.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: AppColors.coral.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.health_and_safety_outlined,
                color: AppColors.coral,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.tr(
                    'আপনার নিরাপত্তা সবচেয়ে জরুরি',
                    'Your safety comes first',
                  ),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            context.tr(
              'এখনই ৯৯৯-এ কল করুন বা আপনার বিশ্বস্ত কাউকে জানান। একা থাকবেন না।',
              'Call 999 now or tell someone you trust. Please do not stay alone.',
            ),
            style: const TextStyle(fontSize: 12, height: 1.45),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              FilledButton.icon(
                key: const Key('companion-call-999'),
                onPressed: onCall,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.coral,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(0, 42),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                ),
                icon: const Icon(Icons.call_rounded, size: 17),
                label: Text(context.tr('৯৯৯ এ কল', 'Call 999')),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: SelectableText(
                  '09612 119911',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.muted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            context.tr(
              'কান পেতে রই — মানসিক সহায়তা (ঢাকা)',
              'Kaan Pete Roi — emotional support line (Dhaka)',
            ),
            style: const TextStyle(fontSize: 10.5, color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}

const _suggestionsBn = [
  'আমার অনেক চাপ লাগছে',
  'একা লাগছে',
  'ঘুম আসছে না',
  'পড়াশোনা নিয়ে দুশ্চিন্তা',
];

const _suggestionsEn = [
  'I feel really stressed',
  'I feel lonely',
  "I can't sleep",
  'I am worried about studies',
];
