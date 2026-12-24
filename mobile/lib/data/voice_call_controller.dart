import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import 'ai_companion_service.dart';

/// Hands-free call states. Every state below is driven by the microphone, the
/// AI backend, or device text-to-speech; nothing is simulated.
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

/// Runs a continuous two-way voice conversation:
/// microphone → speech-to-text → Gemini → text-to-speech → microphone again.
///
/// The user taps "Start call" once. Listening restarts automatically after each
/// spoken reply, and stops only while the AI speaks, while the user is muted, or
/// when the call ends, so recognition and playback never fight for the audio
/// session.
class VoiceCallController extends ChangeNotifier {
  VoiceCallController({
    AiCompanionGateway? service,
    SpeechToText? speech,
    FlutterTts? tts,
    this.bengali = true,
  }) : _service = service,
       _speech = speech,
       _tts = tts;

  static const _greetingBn =
      'হ্যালো! আমি আছি তোমার পাশে। বলো, কী হয়েছে? '
      'তোমার মনের কথা আমাকে বলতে পারো।';
  static const _greetingEn =
      "Hello! I'm here with you. Tell me, what's on your mind? I'm listening.";

  static const _restartDelay = Duration(milliseconds: 320);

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
  bool _muted = false;
  bool _listening = false;
  bool _submitting = false;
  String _ttsLocale = '';
  String _sttLocale = '';

  Timer? _ticker;
  Stopwatch? _stopwatch;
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
  bool get isMuted => _muted;
  bool get isListening => _listening && !_muted;
  bool get isAiSpeaking => _phase == VoiceCallPhase.speaking;
  String get ttsLocale => _ttsLocale;
  String get sttLocale => _sttLocale;
  int get maxDurationSeconds => _maxDurationSeconds;
  String get greeting => bengali ? _greetingBn : _greetingEn;

  /// Human readable microphone state for the call screen.
  String get micStatusLabel {
    if (!isActive) return 'off';
    if (_muted) return 'muted';
    if (!_micAvailable) return 'unavailable';
    if (_listening) return 'active';
    if (_phase == VoiceCallPhase.speaking) return 'pausedForSpeech';
    if (_phase == VoiceCallPhase.thinking) return 'pausedForThinking';
    return 'ready';
  }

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

  /// Starts the call: connects the AI session, prepares the microphone and the
  /// speaker, speaks the greeting, then opens the microphone automatically.
  Future<void> startCall() async {
    if (isActive) return;
    final generation = ++_generation;
    _error = null;
    _userText = '';
    _aiText = '';
    _muted = false;
    _listening = false;
    _submitting = false;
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
    unawaited(_greetThenListen(generation));
  }

  /// Speaks the opening line, then hands the turn to the user automatically.
  Future<void> _greetThenListen(int generation) async {
    final opener = greeting;
    _aiText = opener;
    if (_speechAvailable) {
      _phase = VoiceCallPhase.speaking;
      _notify();
      try {
        await _tts!.speak(opener);
      } catch (_) {
        // A failed greeting must not end the call.
      }
    }
    if (_disposed || generation != _generation || !isActive) return;
    _phase = VoiceCallPhase.ready;
    _notify();
    await _startListening();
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

  /// Opens the microphone without any button press.
  Future<void> _startListening() async {
    if (!isActive || _muted || !_micAvailable || _speech == null) return;
    if (_listening || _submitting) return;
    if (_phase == VoiceCallPhase.thinking || _phase == VoiceCallPhase.speaking) {
      return;
    }
    _listening = true;
    _error = null;
    _userText = '';
    _phase = VoiceCallPhase.listening;
    _notify();
    try {
      await _speech!.listen(
        onResult: _onResult,
        listenOptions: SpeechListenOptions(
          partialResults: true,
          cancelOnError: false,
          listenMode: ListenMode.dictation,
          listenFor: const Duration(seconds: 60),
          pauseFor: const Duration(seconds: 3),
          localeId: _sttLocale.isEmpty ? null : _sttLocale,
        ),
      );
    } catch (_) {
      _listening = false;
      _error = VoiceCallError.speechUnsupported;
      _phase = VoiceCallPhase.ready;
      _notify();
    }
  }

  Future<void> _resumeListening() async {
    if (!isActive || _muted || _disposed) return;
    await Future<void>.delayed(_restartDelay);
    if (!isActive || _muted || _disposed || _listening) return;
    await _startListening();
  }

  Future<void> _cancelListening() async {
    _listening = false;
    try {
      await _speech?.cancel();
    } catch (_) {
      // Cancelling an idle recognizer is safe.
    }
  }

  void _onResult(SpeechRecognitionResult result) {
    final words = result.recognizedWords.trim();
    if (words.isNotEmpty) {
      _userText = words;
      _notify();
    }
    if (result.finalResult && words.isNotEmpty && _listening && !_submitting) {
      _listening = false;
      unawaited(_submit(words));
    }
  }

  void _onSpeechStatus(String status) {
    if (status == 'listening') {
      if (_muted || !isActive) {
        unawaited(_cancelListening());
      }
      return;
    }
    if (status != 'done' && status != 'notListening') return;
    if (!_listening || _submitting) return;
    _listening = false;
    final heard = _userText.trim();
    if (heard.isNotEmpty) {
      unawaited(_submit(heard));
    } else {
      unawaited(_resumeListening());
    }
  }

  void _onSpeechError(SpeechRecognitionError error) {
    if (!_listening) return;
    _listening = false;
    final value = error.errorMsg.toLowerCase();
    if (value.contains('permission') || value.contains('denied')) {
      _error = VoiceCallError.micDenied;
      _phase = VoiceCallPhase.ready;
      _notify();
      return;
    }
    if (value.contains('network') || value.contains('server')) {
      _error = VoiceCallError.unavailable;
      _phase = VoiceCallPhase.ready;
      _notify();
      return;
    }
    // Silence, no match and timeouts are normal in a hands-free loop: treat
    // them as "nothing said yet" and keep listening instead of failing the call.
    if (_userText.trim().isEmpty) {
      _phase = VoiceCallPhase.ready;
      _notify();
      unawaited(_resumeListening());
      return;
    }
    unawaited(_submit(_userText.trim()));
  }

  Future<void> _submit(String heard) async {
    if (_submitting) return;
    final text = heard.trim();
    if (text.isEmpty) {
      unawaited(_resumeListening());
      return;
    }
    _submitting = true;
    final generation = _generation;
    _userText = text;
    _phase = VoiceCallPhase.thinking;
    _error = null;
    _notify();
    await _cancelListening();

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
      if (_speechAvailable && !_muted) {
        _phase = VoiceCallPhase.speaking;
        _notify();
        try {
          await _tts!.speak(reply.reply);
        } catch (_) {
          // A failed utterance must not break the conversation loop.
        }
      }
    } on AiCompanionFailure catch (failure) {
      if (!_disposed && generation == _generation) _failFromService(failure);
      return;
    } finally {
      _submitting = false;
    }
    if (_disposed || generation != _generation || !isActive) return;
    _phase = VoiceCallPhase.ready;
    _notify();
    await _resumeListening();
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

  /// Mutes or unmutes the microphone mid-call. Unmuting listens again at once.
  Future<void> setMuted(bool value) async {
    if (!isActive || _muted == value) return;
    _muted = value;
    if (value) {
      await _cancelListening();
      await _stopSpeaking();
      if (_phase == VoiceCallPhase.listening ||
          _phase == VoiceCallPhase.speaking) {
        _phase = VoiceCallPhase.ready;
      }
      _notify();
      return;
    }
    _error = null;
    _notify();
    await _resumeListening();
  }

  Future<void> toggleMute() => setMuted(!_muted);

  /// Retries after a recoverable error without ending the call.
  Future<void> retry() async {
    if (!isActive) {
      await startCall();
      return;
    }
    _error = null;
    _notify();
    await _resumeListening();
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
    _listening = false;
    _muted = false;
    await _cancelListening();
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
