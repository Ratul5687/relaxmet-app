import 'package:flutter/material.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../data/ai_companion_service.dart';
import '../data/voice_call_controller.dart';
import '../widgets/app_ui.dart';

/// Hands-free voice conversation with RelaxMet AI.
///
/// The user starts the call once. Speech recognition and speech synthesis run on
/// the device; only the text turn is sent to the existing AI Worker.
class VoiceCallScreen extends StatefulWidget {
  const VoiceCallScreen({
    super.key,
    this.controller,
    this.service,
    this.autoStart = true,
  });

  /// Injection point used by tests; production creates its own controller.
  final VoiceCallController? controller;
  final AiCompanionGateway? service;

  /// Opens the call as soon as the screen appears, so a single tap on the entry
  /// button is the only interaction needed to start talking.
  final bool autoStart;

  @override
  State<VoiceCallScreen> createState() => _VoiceCallScreenState();
}

class _VoiceCallScreenState extends State<VoiceCallScreen>
    with SingleTickerProviderStateMixin {
  late final VoiceCallController _controller =
      widget.controller ?? VoiceCallController(service: widget.service);
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onControllerChanged);
    if (widget.autoStart) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_controller.isActive) _controller.startCall();
      });
    }
  }

  void _onControllerChanged() {
    if (!mounted) return;
    final animate =
        _controller.phase == VoiceCallPhase.listening ||
        _controller.phase == VoiceCallPhase.thinking ||
        _controller.phase == VoiceCallPhase.speaking;
    if (animate && !_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    } else if (!animate && _pulse.isAnimating) {
      _pulse.stop();
    }
    setState(() {});
  }

  @override
  void dispose() {
    _controller.removeListener(_onControllerChanged);
    _pulse.dispose();
    if (widget.controller == null) _controller.dispose();
    super.dispose();
  }

  bool get _bengali => Localizations.localeOf(context).languageCode == 'bn';

  @override
  Widget build(BuildContext context) {
    final phase = _controller.phase;
    final active = _controller.isActive;

    return Scaffold(
      key: const Key('voice-call-screen'),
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
                    context.tr('RelaxMet AI ভয়েস', 'RelaxMet AI Voice'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 18),
                  ),
                  const SizedBox(height: 3),
                  StatusPill(
                    label: switch (phase) {
                      VoiceCallPhase.idle => context.tr(
                        'সংযুক্ত নয়',
                        'Not connected',
                      ),
                      VoiceCallPhase.preparing => context.tr(
                        'সংযোগ হচ্ছে…',
                        'Connecting…',
                      ),
                      _ => context.tr('সংযুক্ত', 'Connected'),
                    },
                    icon: active
                        ? Icons.graphic_eq_rounded
                        : Icons.phone_in_talk_outlined,
                    color: active && phase != VoiceCallPhase.preparing
                        ? AppColors.cyan
                        : AppColors.muted,
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          if (active)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Center(
                child: Text(
                  _controller.durationLabel,
                  key: const Key('voice-call-duration'),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.cyan,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _StageCard(
                    pulse: _pulse,
                    phase: phase,
                    bengali: _bengali,
                    userText: _controller.userText,
                    aiText: _controller.aiText,
                  ),
                  if (_controller.error != null) ...[
                    const SizedBox(height: 14),
                    _ErrorCard(
                      error: _controller.error!,
                      bengali: _bengali,
                      onRetry: _controller.error == VoiceCallError.micDenied
                          ? () async {
                              await _controller.endCall();
                              await _controller.startCall();
                            }
                          : _controller.retry,
                    ),
                  ],
                  const SizedBox(height: 18),
                  if (!active)
                    _PrimaryAction(
                      key: const Key('voice-call-start'),
                      label: context.tr('কল শুরু করুন', 'Start call'),
                      icon: Icons.call_rounded,
                      onTap: _controller.startCall,
                    )
                  else ...[
                    _MicPanel(controller: _controller, bengali: _bengali),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _MuteButton(
                            muted: _controller.isMuted,
                            onTap: _controller.toggleMute,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(child: _EndCallButton(onTap: _controller.endCall)),
                      ],
                    ),
                  ],
                  const SizedBox(height: 16),
                  _EngineStatus(controller: _controller, bengali: _bengali),
                  const SizedBox(height: 12),
                  Text(
                    context.tr(
                      'কল শুরু হলে AI নিজেই কথা বলবে, তারপর মাইক চালু হয়ে আপনার কথা শুনবে। কোনো বোতাম চেপে ধরে রাখতে হবে না — স্বাভাবিকভাবে বলুন, থামলে AI নিজেই উত্তর দেবে। উত্তর শুধু এই আলাপে ব্যবহৃত হয়; এটি রোগ নির্ণয় বা থেরাপির বিকল্প নয়।',
                      'Once the call starts the AI greets you, then the microphone stays on so you can speak naturally without holding anything. Replies are used only for this conversation and are not a diagnosis or a replacement for therapy.',
                    ),
                    key: const Key('voice-call-disclaimer'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 10.5,
                      height: 1.45,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StageCard extends StatelessWidget {
  const _StageCard({
    required this.pulse,
    required this.phase,
    required this.bengali,
    required this.userText,
    required this.aiText,
  });

  final Animation<double> pulse;
  final VoiceCallPhase phase;
  final bool bengali;
  final String userText;
  final String aiText;

  @override
  Widget build(BuildContext context) {
    final visual = _phaseVisual(phase, bengali);
    return GlassPanel(
      radius: 26,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          AppColors.card.withValues(alpha: 0.96),
          AppColors.navySoft.withValues(alpha: 0.9),
        ],
      ),
      child: Column(
        children: [
          AnimatedBuilder(
            animation: pulse,
            builder: (context, child) {
              final scale = phase == VoiceCallPhase.idle
                  ? 1.0
                  : 1 + (pulse.value * 0.06);
              return Transform.scale(
                scale: scale,
                child: Container(
                  width: 108,
                  height: 108,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        visual.color.withValues(alpha: 0.34),
                        visual.color.withValues(alpha: 0.06),
                      ],
                    ),
                    border: Border.all(
                      color: visual.color.withValues(alpha: 0.5),
                      width: 1.4,
                    ),
                  ),
                  child: Icon(visual.icon, size: 42, color: visual.color),
                ),
              );
            },
          ),
          const SizedBox(height: 18),
          Text(
            visual.title,
            key: const Key('voice-call-phase'),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            visual.hint,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12,
              height: 1.45,
              color: AppColors.muted,
            ),
          ),
          if (phase == VoiceCallPhase.listening ||
              phase == VoiceCallPhase.speaking) ...[
            const SizedBox(height: 12),
            _ActivityWave(pulse: pulse, color: visual.color),
          ],
          if (userText.isNotEmpty || aiText.isNotEmpty) ...[
            const SizedBox(height: 18),
            if (userText.isNotEmpty)
              _TranscriptTile(
                key: const Key('voice-call-heard'),
                label: bengali ? 'আপনি বলেছেন' : 'You said',
                text: userText,
                accent: AppColors.lavender,
              ),
            if (aiText.isNotEmpty) ...[
              const SizedBox(height: 10),
              _TranscriptTile(
                key: const Key('voice-call-reply'),
                label: bengali ? 'AI উত্তর' : 'AI reply',
                text: aiText,
                accent: AppColors.cyan,
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _ActivityWave extends StatelessWidget {
  const _ActivityWave({required this.pulse, required this.color});

  final Animation<double> pulse;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: pulse,
      builder: (context, _) => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(5, (index) {
          final offset = (index - 2).abs();
          final height = 5 + (pulse.value * (18 - offset * 4));
          return AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: 3,
            height: height,
            margin: const EdgeInsets.symmetric(horizontal: 2),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(3),
            ),
          );
        }),
      ),
    );
  }
}

class _TranscriptTile extends StatelessWidget {
  const _TranscriptTile({
    super.key,
    required this.label,
    required this.text,
    required this.accent,
  });

  final String label;
  final String text;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: accent.withValues(alpha: 0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.4,
              color: accent,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            text,
            style: const TextStyle(
              fontSize: 13,
              height: 1.5,
              color: AppColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.error, required this.bengali, this.onRetry});

  final VoiceCallError error;
  final bool bengali;
  final Future<void> Function()? onRetry;

  @override
  Widget build(BuildContext context) {
    final copy = _errorCopy(error, bengali);
    return Container(
      key: const Key('voice-call-error'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.coral.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.coral.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.info_outline_rounded,
                size: 17,
                color: AppColors.coral,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  copy,
                  style: const TextStyle(
                    fontSize: 12,
                    height: 1.45,
                    color: AppColors.ink,
                  ),
                ),
              ),
            ],
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 8),
            TextButton(
              onPressed: onRetry,
              child: Text(bengali ? 'আবার চেষ্টা করুন' : 'Try again'),
            ),
          ],
        ],
      ),
    );
  }
}

/// Live microphone/connection panel. The microphone stays on by itself; this
/// panel only reports what the call is doing right now.
class _MicPanel extends StatelessWidget {
  const _MicPanel({required this.controller, required this.bengali});

  final VoiceCallController controller;
  final bool bengali;

  @override
  Widget build(BuildContext context) {
    final listening = controller.isListening;
    final speaking = controller.isAiSpeaking;
    final muted = controller.isMuted;
    final thinking = controller.phase == VoiceCallPhase.thinking;
    final Color accent;
    final String label;
    if (muted) {
      accent = AppColors.coral;
      label = bengali ? 'মাইক বন্ধ (মিউট)' : 'Microphone muted';
    } else if (listening) {
      accent = AppColors.cyan;
      label = bengali ? 'মাইক চালু · শুনছি…' : 'Microphone on · Listening…';
    } else if (speaking) {
      accent = AppColors.lavender;
      label = bengali
          ? 'AI বলছে · শেষ হলে আবার শুনব'
          : 'AI speaking · listening resumes after';
    } else if (thinking) {
      accent = AppColors.lavender;
      label = bengali ? 'উত্তর তৈরি হচ্ছে…' : 'Preparing a reply…';
    } else {
      accent = AppColors.cyan;
      label = bengali ? 'সংযুক্ত · মাইক প্রস্তুত' : 'Connected · microphone ready';
    }

    return Container(
      key: const Key('voice-call-mic-status'),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          AnimatedContainer(
            key: const Key('voice-call-listening'),
            duration: const Duration(milliseconds: 240),
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: activeDotColor(accent, listening: listening),
            ),
          ),
          const SizedBox(width: 12),
          Icon(
            muted
                ? Icons.mic_off_rounded
                : listening
                ? Icons.mic_rounded
                : speaking
                ? Icons.volume_up_rounded
                : Icons.mic_none_rounded,
            size: 20,
            color: accent,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: accent,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static Color activeDotColor(Color accent, {required bool listening}) =>
      listening ? accent : accent.withValues(alpha: 0.35);
}

class _MuteButton extends StatelessWidget {
  const _MuteButton({required this.muted, required this.onTap});

  final bool muted;
  final Future<void> Function() onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 50,
      child: OutlinedButton.icon(
        key: const Key('voice-call-mute'),
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          foregroundColor: muted ? AppColors.midnight : AppColors.ink,
          backgroundColor: muted
              ? AppColors.coral.withValues(alpha: 0.9)
              : Colors.transparent,
          side: BorderSide(
            color: (muted ? AppColors.coral : AppColors.line).withValues(
              alpha: 0.7,
            ),
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        icon: Icon(
          muted ? Icons.mic_off_rounded : Icons.mic_rounded,
          size: 18,
        ),
        label: Text(
          muted
              ? context.tr('আনমিউট', 'Unmute')
              : context.tr('মিউট', 'Mute'),
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

class _EndCallButton extends StatelessWidget {
  const _EndCallButton({required this.onTap});

  final Future<void> Function() onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 50,
      child: OutlinedButton.icon(
        key: const Key('voice-call-end'),
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.coral,
          side: BorderSide(color: AppColors.coral.withValues(alpha: 0.5)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        icon: const Icon(Icons.call_end_rounded, size: 18),
        label: Text(
          context.tr('কল শেষ করুন', 'End call'),
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

class _PrimaryAction extends StatelessWidget {
  const _PrimaryAction({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Future<void> Function() onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
      child: FilledButton.icon(
        onPressed: onTap,
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.cyan,
          foregroundColor: AppColors.midnight,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
        icon: Icon(icon, size: 19),
        label: Text(
          label,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
        ),
      ),
    );
  }
}

class _EngineStatus extends StatelessWidget {
  const _EngineStatus({required this.controller, required this.bengali});

  final VoiceCallController controller;
  final bool bengali;

  @override
  Widget build(BuildContext context) {
    if (controller.phase == VoiceCallPhase.idle) {
      return Text(
        bengali
            ? 'মাইক ও স্পিকার প্রস্তুত হলে কল শুরু হবে।'
            : 'The call starts once the microphone and speaker are ready.',
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 11, color: AppColors.muted),
      );
    }
    final parts = <String>[];
    parts.add(
      controller.micAvailable
          ? (bengali ? 'মাইক প্রস্তুত' : 'Microphone ready')
          : (bengali ? 'মাইক নেই' : 'Microphone unavailable'),
    );
    if (controller.sttLocale.isNotEmpty)
      parts.add('STT ${controller.sttLocale}');
    if (controller.ttsLocale.isNotEmpty) {
      parts.add('TTS ${controller.ttsLocale}');
    } else {
      parts.add(bengali ? 'কণ্ঠস্বর নেই' : 'Voice unavailable');
    }
    parts.add(
      bengali
          ? 'সর্বোচ্চ ${(controller.maxDurationSeconds / 60).ceil()} মিনিট'
          : 'Up to ${(controller.maxDurationSeconds / 60).ceil()} min',
    );
    return Text(
      parts.join(' · '),
      key: const Key('voice-call-engines'),
      textAlign: TextAlign.center,
      style: const TextStyle(fontSize: 10.5, color: AppColors.muted),
    );
  }
}

class _PhaseVisual {
  const _PhaseVisual(this.title, this.hint, this.icon, this.color);

  final String title;
  final String hint;
  final IconData icon;
  final Color color;
}

_PhaseVisual _phaseVisual(VoiceCallPhase phase, bool bengali) {
  switch (phase) {
    case VoiceCallPhase.idle:
      return _PhaseVisual(
        bengali ? 'প্রস্তুত' : 'Ready',
        bengali
            ? 'AI ভয়েস সহায়কের সাথে কথা বলতে কল শুরু করুন।'
            : 'Start a call to talk with the AI voice companion.',
        Icons.headset_mic_outlined,
        AppColors.muted,
      );
    case VoiceCallPhase.preparing:
      return _PhaseVisual(
        bengali ? 'প্রস্তুত হচ্ছে…' : 'Preparing…',
        bengali
            ? 'মাইক ও স্পিকারের অনুমতি দিন।'
            : 'Allow microphone and speaker access.',
        Icons.settings_voice_outlined,
        AppColors.lavender,
      );
    case VoiceCallPhase.ready:
      return _PhaseVisual(
        bengali ? 'আপনার কথা শোনার জন্য প্রস্তুত' : 'Ready for your voice',
        bengali
            ? 'মাইক চালু হচ্ছে, কিছু বলুন।'
            : 'The microphone is starting — just speak.',
        Icons.mic_none_rounded,
        AppColors.cyan,
      );
    case VoiceCallPhase.listening:
      return _PhaseVisual(
        bengali ? 'শুনছি…' : 'Listening…',
        bengali
            ? 'স্বাভাবিকভাবে বলুন, থামলে AI উত্তর দেবে।'
            : 'Speak naturally; the AI replies when you pause.',
        Icons.mic_rounded,
        AppColors.cyan,
      );
    case VoiceCallPhase.thinking:
      return _PhaseVisual(
        bengali ? 'ভাবছি…' : 'Thinking…',
        bengali ? 'AI উত্তর তৈরি করছে।' : 'The AI is preparing a reply.',
        Icons.auto_awesome_rounded,
        AppColors.lavender,
      );
    case VoiceCallPhase.speaking:
      return _PhaseVisual(
        bengali ? 'AI বলছে…' : 'AI speaking…',
        bengali
            ? 'থামাতে চাইলে আবার বোতাম চাপুন।'
            : 'Press the button again to interrupt.',
        Icons.volume_up_rounded,
        AppColors.cyan,
      );
  }
}

String _errorCopy(VoiceCallError error, bool bengali) {
  switch (error) {
    case VoiceCallError.notConfigured:
      return bengali
          ? 'এই বিল্ডে Firebase কনফিগার করা নেই, তাই AI ভয়েস পাওয়া যাবে না।'
          : 'Firebase is not configured in this build, so AI voice is unavailable.';
    case VoiceCallError.setupRequired:
      return bengali
          ? 'AI এখনো সার্ভারে চালু হয়নি। অ্যাডমিনকে GEMINI_API_KEY সিক্রেট যোগ করতে হবে।'
          : 'AI is not enabled on the server yet. An admin must add the GEMINI_API_KEY secret.';
    case VoiceCallError.unauthenticated:
      return bengali
          ? 'AI ব্যবহারের জন্য সাইন-ইন দরকার। অ্যাপে অ্যানোনিমাস সাইন-ইন চালু করুন।'
          : 'Sign-in is required. Enable anonymous sign-in for this project.';
    case VoiceCallError.disabled:
      return bengali
          ? 'অ্যাডমিন এখন AI ভয়েস বন্ধ রেখেছেন। পরে আবার চেষ্টা করুন।'
          : 'AI voice is currently disabled by the administrator. Please try again later.';
    case VoiceCallError.maintenance:
      return bengali
          ? 'AI সেবায় রক্ষণাবেক্ষণ চলছে। কিছুক্ষণ পরে চেষ্টা করুন।'
          : 'The AI service is under maintenance. Please try again shortly.';
    case VoiceCallError.rateLimited:
      return bengali
          ? 'আজকের জন্য AI ব্যবহারের সীমা শেষ হয়েছে। কিছুক্ষণ পরে চেষ্টা করুন।'
          : 'The AI usage limit has been reached. Please try again later.';
    case VoiceCallError.timedOut:
      return bengali
          ? 'AI সময়মতো উত্তর দিতে পারেনি। আবার চেষ্টা করুন।'
          : 'The AI took too long to respond. Please try again.';
    case VoiceCallError.unavailable:
      return bengali
          ? 'AI সার্ভারে পৌঁছানো যাচ্ছে না। ইন্টারনেট দেখে আবার চেষ্টা করুন।'
          : 'Could not reach the AI service. Check the connection and retry.';
    case VoiceCallError.micDenied:
      return bengali
          ? 'মাইকের অনুমতি পাওয়া যায়নি। ফোনের সেটিংস থেকে মাইক অনুমতি দিন।'
          : 'Microphone permission was denied. Enable it in device settings.';
    case VoiceCallError.speechUnsupported:
      return bengali
          ? 'এই ডিভাইসে বাংলা ভয়েস রিকগনিশন পাওয়া যাচ্ছে না। ফোনের ভাষা/ভয়েস প্যাক দেখুন।'
          : 'Speech recognition is unavailable on this device. Check its language and voice packs.';
    case VoiceCallError.noSpeech:
      return bengali
          ? 'কোনো কথা শোনা যায়নি। বোতাম চেপে ধরে একটু জোরে বলুন।'
          : 'No speech was detected. Hold the button and speak a little louder.';
    case VoiceCallError.unknown:
      return bengali
          ? 'ভয়েস অনুরোধ ব্যর্থ হয়েছে। আবার চেষ্টা করুন।'
          : 'The voice request failed. Please try again.';
  }
}
