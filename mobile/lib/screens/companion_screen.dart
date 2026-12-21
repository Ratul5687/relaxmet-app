import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../data/companion_controller.dart';
import '../widgets/app_ui.dart';

class CompanionScreen extends StatefulWidget {
  const CompanionScreen({super.key});

  @override
  State<CompanionScreen> createState() => _CompanionScreenState();
}

class _CompanionScreenState extends State<CompanionScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  bool _isBengali(BuildContext context) =>
      Localizations.localeOf(context).languageCode == 'bn';

  Future<void> _send(CompanionController controller, String raw) async {
    final text = raw.trim();
    if (text.isEmpty || controller.isSending) return;
    _input.clear();
    await controller.send(text, bengali: _isBengali(context));
    if (!mounted) return;
    if (controller.persistenceFailed) _showPersistenceWarning();
    _scrollToEnd();
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    });
  }

  void _showPersistenceWarning() {
    if (!mounted) return;
    final bengali = _isBengali(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            bengali ? 'চ্যাট চালু আছে, তবে এই ডিভাইসে সংরক্ষণ করা যায়নি।' : 'Chat is available, but it could not be saved on this device.',
          ),
        ),
      );
  }

  Future<void> _call(String number) async {
    final messenger = ScaffoldMessenger.of(context);
    final bengali = _isBengali(context);
    try {
      final opened = await launchUrl(Uri(scheme: 'tel', path: number));
      if (!mounted) return;
      if (!opened) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              bengali
                  ? 'এই ডিভাইসে কল অ্যাপ খোলা যায়নি। নম্বরটি লিখে রাখুন: $number'
                  : 'Could not open the phone app. Note the number: $number',
            ),
          ),
        );
      }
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

  Future<void> _confirmClear(
    CompanionController controller,
    bool bengali,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(bengali ? 'চ্যাট মুছে ফেলবেন?' : 'Clear this chat?'),
        content: Text(
          bengali
              ? 'এই ডিভাইসে সংরক্ষিত সব কথা মুছে যাবে। এটি ফিরিয়ে আনা যাবে না।'
              : 'All messages stored on this device will be deleted. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(bengali ? 'বাতিল' : 'Cancel'),
          ),
          FilledButton(
            key: const Key('companion-clear-confirm'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.coral,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(bengali ? 'মুছে ফেলুন' : 'Clear'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (confirmed == true) {
      await controller.clearHistory();
      if (mounted && controller.persistenceFailed) _showPersistenceWarning();
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<CompanionController>();
    final bengali = _isBengali(context);
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    return Scaffold(
      key: const Key('companion-screen'),
      appBar: AppBar(
        toolbarHeight: 68,
        titleSpacing: 16,
        title: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppColors.cyan.withValues(alpha: 0.45),
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.cyan.withValues(alpha: 0.18),
                    blurRadius: 18,
                  ),
                ],
              ),
              child: ClipOval(
                child: Image.asset(
                  'assets/images/companion_robot.jpg',
                  fit: BoxFit.cover,
                ),
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr('মনের কথা', 'Companion'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 18),
                  ),
                  const SizedBox(height: 3),
                  StatusPill(
                    label: context.tr('অফলাইন সহায়ক', 'Offline guide'),
                    icon: Icons.cloud_off_rounded,
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            key: const Key('companion-clear'),
            tooltip: context.tr('চ্যাট মুছুন', 'Clear chat'),
            onPressed: controller.isEmpty || controller.isSending
                ? null
                : () => _confirmClear(controller, bengali),
            icon: const Icon(Icons.delete_outline_rounded),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: controller.isLoading
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Column(
                    children: [
                      if (!keyboardOpen) const _DemoBanner(),
                      if (controller.hasCrisisWarning)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                          child: _CrisisCard(onCall: () => _call('999')),
                        ),
                      Expanded(
                        child: controller.isEmpty
                            ? _WelcomeView(
                                bengali: bengali,
                                onPick: (text) => _send(controller, text),
                              )
                            : ListView.builder(
                                controller: _scroll,
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  16,
                                  16,
                                  12,
                                ),
                                itemCount: controller.messages.length,
                                itemBuilder: (context, index) => Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: _MessageBubble(
                                    message: controller.messages[index],
                                    bengali: bengali,
                                  ),
                                ),
                              ),
                      ),
                      if (!controller.isEmpty)
                        _SuggestionBar(
                          onPick: (text) => _send(controller, text),
                        ),
                      _Composer(
                        controller: _input,
                        enabled: !controller.isSending,
                        onSend: () => _send(controller, _input.text),
                      ),
                      if (!keyboardOpen)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                          child: Text(
                            context.tr(
                              'এটি চিকিৎসা নির্ণয় বা থেরাপির বিকল্প নয়। চ্যাট শুধু এই ডিভাইসে সংরক্ষিত থাকে।',
                              'This is not a diagnosis or a replacement for therapy. Chats are stored only on this device.',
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

class _DemoBanner extends StatelessWidget {
  const _DemoBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.card.withValues(alpha: 0.94),
            AppColors.navySoft.withValues(alpha: 0.9),
          ],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.cyan.withValues(alpha: 0.18)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.shield_outlined, size: 19, color: AppColors.cyan),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              context.tr(
                'অফলাইন সহায়ক — এটি প্রকৃত AI বা মানুষ নয়। উত্তরগুলো প্রস্তুত করা নির্দেশনা, রোগ নির্ণয় নয়।',
                'Offline guide — not a real AI or a person. Replies are prepared prompts, never a diagnosis.',
              ),
              key: const Key('companion-demo-banner'),
              style: const TextStyle(
                fontSize: 11.5,
                height: 1.45,
                color: AppColors.muted,
                fontWeight: FontWeight.w600,
              ),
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
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.coral.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(18),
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
                    color: AppColors.ink,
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
            style: const TextStyle(
              fontSize: 12,
              height: 1.45,
              color: AppColors.ink,
            ),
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

class _WelcomeView extends StatelessWidget {
  const _WelcomeView({required this.bengali, required this.onPick});

  final bool bengali;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final suggestions = bengali ? _suggestionsBn : _suggestionsEn;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
      children: [
        Container(
          height: 210,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            border: Border.all(
              color: AppColors.lavender.withValues(alpha: 0.3),
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.lavender.withValues(alpha: 0.18),
                blurRadius: 32,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(29),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  'assets/images/companion_robot.jpg',
                  fit: BoxFit.cover,
                  alignment: const Alignment(0, -0.12),
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Color(0x10050F20),
                        Color(0xE6050F20),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  left: 16,
                  bottom: 15,
                  child: StatusPill(
                    label: context.tr(
                      'ব্যক্তিগত · এই ডিভাইসে',
                      'Private · on-device',
                    ),
                    icon: Icons.lock_outline_rounded,
                    color: AppColors.lavender,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 22),
        Text(
          context.tr('আসসালামু আলাইকুম', 'Hello, I am here'),
          key: const Key('companion-welcome'),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall
              ?.copyWith(fontSize: 26, letterSpacing: -0.3),
        ),
        const SizedBox(height: 8),
        Text(
          context.tr(
            'আজ কেমন লাগছে? যা মনে আসে লিখুন — বিচার ছাড়া শুনব।',
            'How are you feeling today? Write whatever comes to mind — I will listen without judgement.',
          ),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 24),
        SectionHeading(
          title: context.tr('শুরু করতে একটা বেছে নিন', 'Pick one to start'),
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
    return GlassPanel(
      onTap: onTap,
      radius: 18,
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
      gradient: LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [
          AppColors.card.withValues(alpha: 0.96),
          AppColors.navySoft.withValues(alpha: 0.88),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.cyan.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(11),
            ),
            child: const Icon(
              Icons.format_quote_rounded,
              size: 17,
              color: AppColors.cyan,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.ink,
              ),
            ),
          ),
          const SizedBox(width: 8),
          const Icon(
            Icons.arrow_forward_rounded,
            size: 17,
            color: AppColors.lavender,
          ),
        ],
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

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message, required this.bengali});

  final CompanionMessage message;
  final bool bengali;

  @override
  Widget build(BuildContext context) {
    final isUser = message.isUser;
    final bubbleColor = isUser
        ? null
        : message.crisis
        ? AppColors.coral.withValues(alpha: 0.12)
        : AppColors.lightCard;
    final bubbleGradient = isUser
        ? const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.cyan, AppColors.lavender],
          )
        : null;
    final textColor = isUser
        ? AppColors.midnight
        : message.crisis
        ? AppColors.ink
        : AppColors.lightInk;
    final border = message.crisis
        ? Border.all(color: AppColors.coral.withValues(alpha: 0.55))
        : isUser
        ? null
        : Border.all(color: Colors.white.withValues(alpha: 0.72));

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width > 640
              ? 520
              : MediaQuery.sizeOf(context).width * 0.82,
        ),
        child: Column(
          crossAxisAlignment: isUser
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
              decoration: BoxDecoration(
                color: bubbleColor,
                gradient: bubbleGradient,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(22),
                  topRight: const Radius.circular(22),
                  bottomLeft: Radius.circular(isUser ? 22 : 7),
                  bottomRight: Radius.circular(isUser ? 7 : 22),
                ),
                border: border,
                boxShadow: [
                  BoxShadow(
                    color: isUser
                        ? AppColors.cyan.withValues(alpha: 0.12)
                        : Colors.black.withValues(alpha: 0.12),
                    blurRadius: 18,
                    offset: const Offset(0, 7),
                  ),
                ],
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
                    style: TextStyle(
                      color: textColor,
                      fontSize: 13.5,
                      height: 1.55,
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

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.enabled,
    required this.onSend,
  });

  final TextEditingController controller;
  final bool enabled;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 9),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.navy.withValues(alpha: 0.98),
            AppColors.midnight.withValues(alpha: 0.98),
          ],
        ),
        border: const Border(top: BorderSide(color: AppColors.line)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              key: const Key('companion-input'),
              controller: controller,
              minLines: 1,
              maxLines: 4,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => onSend(),
              style: const TextStyle(color: AppColors.ink),
              cursorColor: AppColors.cyan,
              decoration: InputDecoration(
                hintText: context.tr(
                  'আপনার মন খুলে লিখুন…',
                  'Write what is on your mind…',
                ),
                hintStyle: const TextStyle(color: AppColors.muted),
                fillColor: AppColors.navySoft.withValues(alpha: 0.8),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 13,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.cyan, AppColors.lavender],
              ),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: AppColors.cyan.withValues(alpha: 0.22),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: FilledButton(
              key: const Key('companion-send'),
              onPressed: enabled ? onSend : null,
              style: FilledButton.styleFrom(
                backgroundColor: Colors.transparent,
                foregroundColor: AppColors.midnight,
                disabledBackgroundColor: AppColors.line,
                shadowColor: Colors.transparent,
                minimumSize: Size.zero,
                padding: EdgeInsets.zero,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: enabled
                  ? const Icon(Icons.arrow_upward_rounded, size: 21)
                  : const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: AppColors.muted,
                      ),
                    ),
            ),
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
