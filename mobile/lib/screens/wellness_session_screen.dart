import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../data/wellness_catalog.dart';
import '../data/wellness_controller.dart';
import '../data/wellness_session.dart';
import '../widgets/app_ui.dart';

class WellnessSessionScreen extends StatefulWidget {
  const WellnessSessionScreen({super.key, required this.activity});

  final WellnessActivity activity;

  @override
  State<WellnessSessionScreen> createState() => _WellnessSessionScreenState();
}

class _WellnessSessionScreenState extends State<WellnessSessionScreen>
    with WidgetsBindingObserver {
  late final WellnessSession _session;
  Timer? _timer;
  bool _recorded = false;

  bool get _isBreathing => widget.activity.kind == WellnessKind.breathing;

  @override
  void initState() {
    super.initState();
    _session = WellnessSession(
      activity: widget.activity,
      onCompleted: _onCompleted,
    );
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _session.start();
        _startTimer();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _session.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _session.pause();
      _timer?.cancel();
    }
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      _session.advance(const Duration(milliseconds: 100));
    });
  }

  void _onCompleted() {
    _timer?.cancel();
    if (_recorded || !mounted) return;
    _recorded = true;
    context.read<WellnessController>().record(widget.activity);
  }

  void _restart() {
    _recorded = false;
    _session.restart();
    _startTimer();
  }

  void _toggle() {
    _session.toggle();
    if (_session.running) {
      _startTimer();
    } else {
      _timer?.cancel();
    }
  }

  @override
  Widget build(BuildContext context) {
    final bengali = Localizations.localeOf(context).languageCode == 'bn';

    return Scaffold(
      key: const Key('wellness-session-screen'),
      appBar: AppBar(title: Text(widget.activity.title(bengali))),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListenableBuilder(
              listenable: _session,
              builder: (context, _) {
                if (_session.finished) {
                  return _CompletionPanel(
                    activity: widget.activity,
                    bengali: bengali,
                    onAgain: _restart,
                    onClose: () => Navigator.of(context).pop(),
                  );
                }
                return _sessionBody(context, bengali);
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _sessionBody(BuildContext context, bool bengali) {
    final phase = _session.phase;
    final hint = phase.hint(bengali);
    final isGrounding = !_isBreathing;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      child: Column(
        children: [
          if (_isBreathing)
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                for (
                  var index = 0;
                  index < widget.activity.phases.length;
                  index++
                )
                  _PhasePill(
                    label: widget.activity.phases[index].label(bengali),
                    active: index == _session.phaseIndex,
                  ),
              ],
            )
          else
            Text(
              context.tr(
                'ধাপ ${_session.phaseIndex + 1} / ${_session.phaseCount}',
                'Step ${_session.phaseIndex + 1} of ${_session.phaseCount}',
              ),
              key: const Key('wellness-step-label'),
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.muted,
                letterSpacing: 0.4,
              ),
            ),
          const SizedBox(height: 26),
          _BreathCircle(
            phase: phase,
            secondsLeft: _session.phaseSecondsLeft,
            started: _session.started,
            running: _session.running,
            grounding: isGrounding,
          ),
          const SizedBox(height: 24),
          if (hint.isNotEmpty) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: AppColors.card.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: AppColors.line.withValues(alpha: 0.75),
                ),
              ),
              child: Text(
                hint,
                key: const Key('wellness-phase-hint'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.55,
                  color: AppColors.muted,
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: _session.overallProgress,
              minHeight: 7,
              backgroundColor: AppColors.line.withValues(alpha: 0.7),
              color: AppColors.cyan,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Text(
                _isBreathing
                    ? context.tr(
                        'চক্র ${_session.cycleNumber} / ${widget.activity.cycles}',
                        'Cycle ${_session.cycleNumber} of ${widget.activity.cycles}',
                      )
                    : context.tr('গ্রাউন্ডিং অনুশীলন', 'Grounding practice'),
                key: const Key('wellness-cycle-label'),
                style: const TextStyle(fontSize: 11, color: AppColors.muted),
              ),
              const Spacer(),
              Text(
                '${_session.phaseRemaining.inSeconds + 1}s',
                style: const TextStyle(fontSize: 11, color: AppColors.muted),
              ),
            ],
          ),
          const SizedBox(height: 26),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('wellness-restart'),
                  onPressed: _restart,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.ink,
                    backgroundColor: AppColors.card.withValues(alpha: 0.5),
                  ),
                  icon: const Icon(Icons.replay_rounded, size: 18),
                  label: Text(context.tr('আবার শুরু', 'Restart')),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: GradientButton(
                  key: const Key('wellness-toggle'),
                  onPressed: _toggle,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _session.running
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          size: 20,
                        ),
                        const SizedBox(width: 7),
                        Text(
                          _session.running
                              ? context.tr('বিরতি', 'Pause')
                              : context.tr('চালিয়ে যান', 'Resume'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            context.tr(
              'শ্বাসকষ্ট, বুকে ব্যথা বা মাথা ঘোরা হলে সাথে সাথে থামুন।',
              'Stop right away if you feel breathless, chest pain, or dizzy.',
            ),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 10.5, color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}

class _PhasePill extends StatelessWidget {
  const _PhasePill({required this.label, required this.active});

  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: active ? null : AppColors.card.withValues(alpha: 0.78),
        gradient: active
            ? const LinearGradient(colors: [AppColors.cyan, AppColors.lavender])
            : null,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: active
              ? Colors.transparent
              : AppColors.line.withValues(alpha: 0.75),
        ),
        boxShadow: active
            ? [
                BoxShadow(
                  color: AppColors.cyan.withValues(alpha: 0.16),
                  blurRadius: 14,
                ),
              ]
            : null,
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: active ? FontWeight.w800 : FontWeight.w500,
          color: active ? AppColors.midnight : AppColors.muted,
        ),
      ),
    );
  }
}

class _BreathCircle extends StatelessWidget {
  const _BreathCircle({
    required this.phase,
    required this.secondsLeft,
    required this.started,
    required this.running,
    required this.grounding,
  });

  final WellnessPhase phase;
  final int secondsLeft;
  final bool started;
  final bool running;
  final bool grounding;

  @override
  Widget build(BuildContext context) {
    final bengali = Localizations.localeOf(context).languageCode == 'bn';
    final scale = !started ? 0.72 : phase.breathScale;
    return SizedBox(
      width: 262,
      height: 262,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 250,
            height: 250,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.mint.withValues(alpha: 0.7),
              border: Border.all(color: AppColors.line),
            ),
          ),
          AnimatedScale(
            scale: grounding ? 1 : scale,
            duration: grounding
                ? const Duration(milliseconds: 300)
                : phase.duration,
            curve: Curves.easeInOut,
            child: Container(
              width: 216,
              height: 216,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [AppColors.pine, Color(0xFF2AA98F)],
                ),
              ),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (grounding)
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Icon(
                    Icons.spa_rounded,
                    color: Colors.white70,
                    size: 22,
                  ),
                ),
              Text(
                '$secondsLeft',
                key: const Key('wellness-seconds'),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 46,
                  fontWeight: FontWeight.w800,
                  height: 1,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                phase.label(bengali),
                key: const Key('wellness-phase-label'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Icon(
                running ? Icons.graphic_eq_rounded : Icons.pause_rounded,
                color: Colors.white70,
                size: 14,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CompletionPanel extends StatelessWidget {
  const _CompletionPanel({
    required this.activity,
    required this.bengali,
    required this.onAgain,
    required this.onClose,
  });

  final WellnessActivity activity;
  final bool bengali;
  final VoidCallback onAgain;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 96,
                height: 96,
                key: const Key('wellness-complete'),
                decoration: BoxDecoration(
                  color: AppColors.mint,
                  borderRadius: BorderRadius.circular(32),
                ),
                child: const Icon(
                  Icons.check_rounded,
                  size: 46,
                  color: AppColors.pine,
                ),
              ),
              const SizedBox(height: 22),
              Text(
                context.tr('সেশন সম্পন্ন', 'Session complete'),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Text(
                '${activity.title(bengali)} · ${activity.totalMinutes} '
                '${bengali ? 'মিনিট' : 'min'}',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 8),
              Text(
                context.tr(
                  'কেমন লাগছে? একটু পানি খান, তারপর ধীরে স্বাভাবিক কাজে ফিরুন।',
                  'How do you feel? Drink some water, then return to your day slowly.',
                ),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 26),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const Key('wellness-again'),
                  onPressed: onAgain,
                  child: Text(context.tr('আরেকবার করুন', 'Do it again')),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  key: const Key('wellness-close'),
                  onPressed: onClose,
                  child: Text(context.tr('শেষ করুন', 'Finish')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
