import 'package:flutter/foundation.dart';

import 'wellness_catalog.dart';

/// Drives one breathing or grounding activity.
///
/// Time is advanced explicitly with [advance] so the session can be tested
/// without real timers.
class WellnessSession extends ChangeNotifier {
  WellnessSession({required this.activity, this.onCompleted});

  final WellnessActivity activity;
  final VoidCallback? onCompleted;

  int _phaseIndex = 0;
  Duration _phaseElapsed = Duration.zero;
  int _completedCycles = 0;
  bool _running = false;
  bool _finished = false;

  int get phaseIndex => _phaseIndex;
  int get phaseCount => activity.phases.length;
  WellnessPhase get phase => activity.phases[_phaseIndex];
  int get completedCycles => _completedCycles;
  int get cycleNumber =>
      (_completedCycles + 1).clamp(1, activity.cycles).toInt();
  bool get running => _running;
  bool get finished => _finished;
  bool get started => _running || _phaseElapsed > Duration.zero;

  Duration get phaseDuration => phase.duration;

  Duration get phaseRemaining {
    final remaining = phaseDuration - _phaseElapsed;
    return remaining.isNegative ? Duration.zero : remaining;
  }

  int get phaseSecondsLeft => (phaseRemaining.inMilliseconds / 1000)
      .ceil()
      .clamp(0, phase.seconds)
      .toInt();

  double get phaseProgress {
    final total = phaseDuration.inMilliseconds;
    if (total <= 0) return 0;
    return (_phaseElapsed.inMilliseconds / total).clamp(0, 1).toDouble();
  }

  double get overallProgress {
    final total = activity.totalSeconds;
    if (total <= 0) return 0;
    final completed =
        _completedCycles * activity.cycleSeconds +
        _phaseElapsed.inMilliseconds / 1000 +
        _phaseIndexSecondsBefore;
    return (completed / total).clamp(0, 1).toDouble();
  }

  double get _phaseIndexSecondsBefore {
    var seconds = 0;
    for (var index = 0; index < _phaseIndex; index++) {
      seconds += activity.phases[index].seconds;
    }
    return seconds.toDouble();
  }

  void start() {
    if (_finished || _running) return;
    _running = true;
    notifyListeners();
  }

  void pause() {
    if (!_running) return;
    _running = false;
    notifyListeners();
  }

  void toggle() {
    if (_finished) return;
    _running = !_running;
    notifyListeners();
  }

  void restart() {
    _phaseIndex = 0;
    _phaseElapsed = Duration.zero;
    _completedCycles = 0;
    _finished = false;
    _running = true;
    notifyListeners();
  }

  void advance(Duration delta) {
    if (!_running || _finished || delta <= Duration.zero) return;
    var remaining = delta;
    var completed = false;

    while (remaining > Duration.zero && !_finished) {
      final left = phaseDuration - _phaseElapsed;
      if (remaining < left) {
        _phaseElapsed += remaining;
        remaining = Duration.zero;
        break;
      }
      remaining -= left;
      _phaseElapsed = Duration.zero;
      _phaseIndex++;
      if (_phaseIndex >= activity.phases.length) {
        _phaseIndex = 0;
        _completedCycles++;
        if (_completedCycles >= activity.cycles) {
          _finished = true;
          _running = false;
          completed = true;
        }
      }
    }

    notifyListeners();
    if (completed) onCompleted?.call();
  }
}
