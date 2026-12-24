import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import 'ai_companion_service.dart';

/// Turn-based voice states. There is no simulated call: every state below is
/// driven by the microphone, the Gemini callable, or device text-to-speech.
enum VoiceCallPhase { idle, preparing, ready, listening, thinking, speaking }

enum VoiceCallError {
  notConfigured,
  setupRequired,
  unauthenticated,
  disabled,
  maintenance,
  rateLimited,
  timedOut,
  unavailable,
  micDenied,
  speechUnsupported,
  noSpeech,
  unknown,
}

/// Coordinates microphone → Gemini → speaker for one call session.
///
/// Push-to-talk is used instead of full duplex so cost and battery stay low and
/// Bangla recognition stays reliable on mid-range Android devices.
class VoiceCallController extends ChangeNotifier {
  VoiceCallController({
    AiCompanionGateway? service,
    SpeechToText? speech,
    FlutterTts? tts,
    this.bengali = true,
  }) : _service = service,
       _speech = speech,
       _tts = tts;

  AiCompanionGateway? _service;
  SpeechToText? _speech;
  FlutterTts? _tts;

  bool bengali;

  VoiceCallPhase _phase = VoiceCallPhase.idle;
  VoiceCallError? _error;
  String _userText = '';
  String _aiText = '';
  String _conversationId = '';
  String _voiceCallId = '';
  int _maxDurationSeconds = 300;
  Duration _duration = Duration.zero;
  bool _micAvailable = false;
  bool _speechAvailable = false;
  String _ttsLocale = '';
  String _sttLocale = '';

  Timer? _ticker;
  Stopwatch? _stopwatch;
  bool _submitting = false;
  bool _disposed = false;
  int _generation = 0;

  VoiceCallPhase get phase => _phase;
  VoiceCallError? get error => _error;
  String get userText => _userText;
  String get aiText => _aiText;
  Duration get duration => _duration;
  bool get isActive => _phase != VoiceCallPhase.idle;
  bool get micAvailable => _micAvailable;
  bool get speechAvailable => _speechAvailable;
  String get ttsLocale => _ttsLocale;
  String get sttLocale => _sttLocale;
  int get maxDurationSeconds => _maxDurationSeconds;

  String get durationLabel {
    final minutes = _duration.inMinutes.toString().padLeft(2, '0');
    final seconds = (_duration.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  void setBengali(bool value) {
    if (bengali == value) return;
    bengali = value;
    _notify();
  }

  void clearError() {
    if (_error == null) return;
    _error = null;
    _notify();
  }

  /// Starts a call: prepares the device voice engines and begins the timer.
  /// The microphone is only opened when the user actually holds to talk.
  Future<void> startCall() async {
    if (isActive) return;
    final generation = ++_generation;
    _error = null;
    _userText = '';
    _aiText = '';
    _phase = VoiceCallPhase.preparing;
    _notify();

    try {
      _service ??= await AiCompanionService.instance();
      final session = await _service!.startVoiceCall();
      if (_disposed || generation != _generation) {
        unawaited(_service!.finishVoiceCall(session.callId).catchError((_) {}));
        return;
      }
      _voiceCallId = session.callId;
      _maxDurationSeconds = session.maxDurationSeconds;
    } on AiCompanionFailure catch (failure) {
      if (generation == _generation) _failFromService(failure);
      return;
    }

    _speech ??= SpeechToText();
    _tts ??= FlutterTts();

    try {
      _micAvailable = await _speech!.initialize(
        onStatus: _onSpeechStatus,
        onError: _onSpeechError,
      );
    } catch (_) {
      if (generation != _generation || _disposed) return;
      _error = VoiceCallError.speechUnsupported;
      _phase = VoiceCallPhase.idle;
      _finishRemoteSession();
      _notify();
      return;
    }
    if (_disposed || generation != _generation) {
      _finishRemoteSession();
      return;
    }
    if (!_micAvailable) {
      _error = VoiceCallError.micDenied;
      _phase = VoiceCallPhase.idle;
      _finishRemoteSession();
      _notify();
      return;
    }

    _sttLocale = await _preferredSttLocale();
    _speechAvailable = await _prepareTts();
    if (_disposed || generation != _generation) {
      _finishRemoteSession();
      return;
    }

    _phase = VoiceCallPhase.ready;
    _startTimer();
    _notify();
  }

  Future<String> _preferredSttLocale() async {
    try {
      final locales = await _speech!.locales();
      final prefix = bengali ? 'bn' : 'en';
      for (final locale in locales) {
        if (locale.localeId.toLowerCase().startsWith(prefix)) {
          return locale.localeId;
        }
      }
    } catch (_) {
      // Device locale listing is optional; the system default still works.
    }
    return '';
  }

  /// Returns true when a spoken reply is possible on this device.
  Future<bool> _prepareTts() async {
    final tts = _tts!;
    try {
      await tts.awaitSpeakCompletion(true);
      await tts.setSpeechRate(0.5);
      await tts.setVolume(1.0);
      await tts.setPitch(1.0);
      for (final candidate in const ['bn-BD', 'bn-IN', 'bn']) {
        final available = await tts.isLanguageAvailable(candidate);
        if (available == true || available == 1) {
          await tts.setLanguage(candidate);
          _ttsLocale = candidate;
          return true;
        }
      }
      await tts.setLanguage('en-US');
      _ttsLocale = 'en-US';
      return true;
    } catch (_) {
      _ttsLocale = '';
      return false;
    }
  }

  /// Push-to-talk press. Cancels any reply that is currently being spoken.
  Future<void> beginListening() async {
    if (_phase != VoiceCallPhase.ready) {
      if (_phase == VoiceCallPhase.speaking) {
        await _stopSpeaking();
        _phase = VoiceCallPhase.ready;
        _notify();
      } else {
        return;
      }
    }
    if (_submitting || _speech == null) return;
    _error = null;
    _userText = '';
    _phase = VoiceCallPhase.listening;
    _notify();
    try {
      await _speech!.listen(
        onResult: _onResult,
        listenOptions: SpeechListenOptions(
          partialResults: true,
          cancelOnError: true,
          listenMode: ListenMode.dictation,
          listenFor: const Duration(seconds: 45),
          pauseFor: const Duration(seconds: 3),
          localeId: _sttLocale.isEmpty ? null : _sttLocale,
        ),
      );
    } catch (_) {
      _error = VoiceCallError.speechUnsupported;
      _phase = VoiceCallPhase.ready;
      _notify();
    }
  }

  /// Push-to-talk release. Stops the microphone and sends what was heard.
  Future<void> endListening() async {
    if (_phase != VoiceCallPhase.listening) return;
    try {
      await _speech?.stop();
    } catch (_) {
      // Stopping an already-finished recognizer is harmless.
    }
    await Future<void>.delayed(const Duration(milliseconds: 350));
    if (_phase == VoiceCallPhase.listening) await _submit();
  }

  void _onResult(SpeechRecognitionResult result) {
    final words = result.recognizedWords.trim();
    if (words.isNotEmpty) {
      _userText = words;
      _notify();
    }
    if (result.finalResult &&
        words.isNotEmpty &&
        _phase == VoiceCallPhase.listening) {
      unawaited(_submit());
    }
  }

  void _onSpeechStatus(String status) {
    if (status == 'done' && _phase == VoiceCallPhase.listening) {
      unawaited(_submit());
    }
  }

  void _onSpeechError(SpeechRecognitionError error) {
    final value = error.errorMsg.toLowerCase();
    _error = value.contains('permission') || value.contains('denied')
        ? VoiceCallError.micDenied
        : value.contains('network')
        ? VoiceCallError.unavailable
        : VoiceCallError.speechUnsupported;
    if (_phase == VoiceCallPhase.listening) _phase = VoiceCallPhase.ready;
    _notify();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final text = _userText.trim();
    if (text.isEmpty) {
      _phase = VoiceCallPhase.ready;
      _error = VoiceCallError.noSpeech;
      _notify();
      return;
    }
    _submitting = true;
    final generation = _generation;
    _phase = VoiceCallPhase.thinking;
    _notify();

    try {
      final reply = await _service!.send(
        message: text,
        conversationId: _conversationId.isEmpty ? null : _conversationId,
        mode: 'voice',
      );
      if (_disposed || generation != _generation) return;
      _conversationId = reply.conversationId;
      _aiText = reply.reply;
      _error = null;
      if (!_speechAvailable) {
        _phase = VoiceCallPhase.ready;
        _notify();
        return;
      }
      _phase = VoiceCallPhase.speaking;
      _notify();
      await _tts!.speak(reply.reply);
      if (_disposed || generation != _generation) return;
      _phase = VoiceCallPhase.ready;
      _notify();
    } on AiCompanionFailure catch (failure) {
      if (_disposed || generation != _generation) return;
      _failFromService(failure);
    } finally {
      _submitting = false;
    }
  }

  void _failFromService(AiCompanionFailure failure) {
    _error = switch (failure.kind) {
      AiFailureKind.notConfigured => VoiceCallError.notConfigured,
      AiFailureKind.setupRequired => VoiceCallError.setupRequired,
      AiFailureKind.unauthenticated => VoiceCallError.unauthenticated,
      AiFailureKind.disabled => VoiceCallError.disabled,
      AiFailureKind.maintenance => VoiceCallError.maintenance,
      AiFailureKind.rateLimited => VoiceCallError.rateLimited,
      AiFailureKind.timedOut => VoiceCallError.timedOut,
      AiFailureKind.unavailable => VoiceCallError.unavailable,
      AiFailureKind.invalidRequest => VoiceCallError.unknown,
      AiFailureKind.unknown => VoiceCallError.unknown,
    };
    if (_error == VoiceCallError.setupRequired ||
        _error == VoiceCallError.notConfigured ||
        _error == VoiceCallError.disabled ||
        _error == VoiceCallError.maintenance) {
      _stopTimer();
      _phase = VoiceCallPhase.idle;
      _finishRemoteSession();
    } else {
      _phase = VoiceCallPhase.ready;
    }
    _notify();
  }

  Future<void> _stopSpeaking() async {
    try {
      await _tts?.stop();
    } catch (_) {
      // A finished utterance has nothing to stop.
    }
  }

  /// Ends the call and releases the microphone and speaker.
  Future<void> endCall() async {
    _generation++;
    _stopTimer();
    try {
      await _speech?.cancel();
    } catch (_) {
      // Cancelling an idle recognizer is safe.
    }
    await _stopSpeaking();
    _phase = VoiceCallPhase.idle;
    _duration = Duration.zero;
    _finishRemoteSession();
    _notify();
  }

  void _finishRemoteSession() {
    final callId = _voiceCallId;
    _voiceCallId = '';
    final service = _service;
    if (callId.isEmpty || service == null) return;
    unawaited(
      service.finishVoiceCall(callId).catchError((_) {
        // The server caps abandoned sessions; ending the local call stays fast.
      }),
    );
  }

  void _startTimer() {
    _stopTimer();
    _stopwatch = Stopwatch()..start();
    _duration = Duration.zero;
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      _duration = _stopwatch?.elapsed ?? Duration.zero;
      if (_duration.inSeconds >= _maxDurationSeconds) {
        unawaited(endCall());
        return;
      }
      _notify();
    });
  }

  void _stopTimer() {
    _ticker?.cancel();
    _ticker = null;
    _stopwatch?.stop();
    _stopwatch = null;
  }

  void _notify() {
    if (_disposed) return;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _stopTimer();
    _finishRemoteSession();
    _speech?.cancel();
    _tts?.stop();
    super.dispose();
  }
}
