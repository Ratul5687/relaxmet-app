import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:monerbondhu_wellness/data/ai_companion_service.dart';
import 'package:monerbondhu_wellness/data/voice_call_controller.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

class _FakeGateway implements AiCompanionGateway {
  String? lastMode;
  String? lastConversationId;
  int sendCalls = 0;
  int finishCalls = 0;
  String reply = 'আমি শুনছি, তুমি একা নও।';

  @override
  Future<AiAvailability> getAvailability() async => const AiAvailability(
    configured: true,
    enabled: true,
    textChatEnabled: true,
    voiceCallEnabled: true,
    audioRecommendationsEnabled: true,
    maintenanceMode: false,
    maxVoiceDurationSeconds: 300,
    model: 'test-model',
    reason: 'ok',
  );

  @override
  Future<AiCompanionReply> send({
    required String message,
    String? conversationId,
    String mode = 'text',
  }) async {
    sendCalls++;
    lastMode = mode;
    lastConversationId = conversationId;
    return AiCompanionReply(
      reply: reply,
      conversationId: 'conv-voice-1',
    );
  }

  @override
  Future<List<AiConversationSummary>> listConversations() async =>
      const <AiConversationSummary>[];

  @override
  Future<List<AiStoredMessage>> loadConversation(String conversationId) async =>
      const <AiStoredMessage>[];

  @override
  Future<void> deleteConversation(String conversationId) async {}

  @override
  Future<AiVoiceSession> startVoiceCall() async =>
      const AiVoiceSession(callId: 'call-voice', maxVoiceDurationSeconds: 300);

  @override
  Future<void> finishVoiceCall(String callId) async {
    finishCalls++;
  }
}

/// Stands in for the device recognizer: it records when listening starts and
/// lets the test push a final transcript exactly like Android does.
class _FakeSpeech extends SpeechToText {
  SpeechResultListener? _results;
  SpeechStatusListener? _status;
  int listenCalls = 0;
  int cancelCalls = 0;
  String? lastLocale;
  bool initialized = false;

  @override
  Future<bool> initialize({
    SpeechErrorListener? onError,
    SpeechStatusListener? onStatus,
    dynamic debugLogging = false,
    Duration finalTimeout = const Duration(seconds: 30),
    List<SpeechConfigOption>? options,
  }) async {
    _status = onStatus;
    initialized = true;
    return true;
  }

  @override
  Future<List<LocaleName>> locales() async =>
      <LocaleName>[LocaleName('bn_BD', 'Bangla (Bangladesh)')];

  @override
  Future<dynamic> listen({
    SpeechResultListener? onResult,
    dynamic listenFor,
    dynamic pauseFor,
    dynamic localeId,
    SpeechSoundLevelChange? onSoundLevelChange,
    dynamic cancelOnError = false,
    dynamic partialResults = true,
    dynamic onDevice = false,
    dynamic listenMode,
    dynamic sampleRate = 0,
    SpeechListenOptions? listenOptions,
  }) async {
    listenCalls++;
    _results = onResult;
    lastLocale = listenOptions?.localeId;
    _status?.call('listening');
  }

  @override
  Future<void> stop() async {}

  @override
  Future<void> cancel() async {
    cancelCalls++;
  }

  /// Simulates the user finishing a sentence.
  void hear(String words) {
    _results?.call(
      SpeechRecognitionResult(
        <SpeechRecognitionWords>[
          SpeechRecognitionWords(words, null, 0.9),
        ],
        ResultType.finalResult.value,
      ),
    );
  }
}

class _FakeTts extends FlutterTts {
  final List<String> spoken = <String>[];
  String? language;
  int stopCalls = 0;

  @override
  Future<dynamic> awaitSpeakCompletion(bool awaitCompletion) async => 1;

  @override
  Future<dynamic> setSpeechRate(double rate) async => 1;

  @override
  Future<dynamic> setVolume(double volume) async => 1;

  @override
  Future<dynamic> setPitch(double pitch) async => 1;

  @override
  Future<dynamic> isLanguageAvailable(String language) async => true;

  @override
  Future<dynamic> setLanguage(String language) async {
    this.language = language;
    return 1;
  }

  @override
  Future<dynamic> speak(String text, {bool focus = false}) async {
    spoken.add(text);
    return 1;
  }

  @override
  Future<dynamic> stop() async {
    stopCalls++;
    return 1;
  }
}

Future<void> _until(bool Function() condition, {String? reason}) async {
  final deadline = DateTime.now().add(const Duration(seconds: 3));
  while (!condition()) {
    if (DateTime.now().isAfter(deadline)) {
      fail(reason ?? 'condition was not reached');
    }
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

void main() {
  test('starting a call greets the user and opens the microphone by itself', () async {
    final speech = _FakeSpeech();
    final tts = _FakeTts();
    final controller = VoiceCallController(
      service: _FakeGateway(),
      speech: speech,
      tts: tts,
    );
    addTearDown(controller.dispose);

    await controller.startCall();
    await _until(() => controller.phase == VoiceCallPhase.listening);

    expect(tts.spoken.first, contains('হ্যালো'));
    expect(controller.aiText, contains('আমি আছি তোমার পাশে'));
    expect(speech.listenCalls, 1);
    expect(speech.lastLocale, 'bn_BD');
    expect(controller.isListening, isTrue);
    expect(controller.micStatusLabel, 'active');
    expect(controller.ttsLocale, 'bn-BD');
  });

  test('a spoken sentence is answered and the microphone reopens automatically', () async {
    final gateway = _FakeGateway();
    final speech = _FakeSpeech();
    final tts = _FakeTts();
    final controller = VoiceCallController(
      service: gateway,
      speech: speech,
      tts: tts,
    );
    addTearDown(controller.dispose);

    await controller.startCall();
    await _until(() => controller.phase == VoiceCallPhase.listening);

    speech.hear('আজ আমার মন ভালো নেই');
    await _until(() => gateway.sendCalls == 1);
    expect(gateway.lastMode, 'voice');
    await _until(() => tts.spoken.contains(gateway.reply));
    await _until(
      () => controller.phase == VoiceCallPhase.listening && speech.listenCalls == 2,
      reason: 'the call must listen again after speaking',
    );

    expect(controller.userText, 'আজ আমার মন ভালো নেই');
    expect(controller.aiText, gateway.reply);
    expect(controller.isListening, isTrue);
    expect(controller.error, isNull);
  });

  test('mute closes the microphone and unmute listens again', () async {
    final speech = _FakeSpeech();
    final tts = _FakeTts();
    final controller = VoiceCallController(
      service: _FakeGateway(),
      speech: speech,
      tts: tts,
    );
    addTearDown(controller.dispose);

    await controller.startCall();
    await _until(() => controller.phase == VoiceCallPhase.listening);

    await controller.setMuted(true);
    expect(controller.isMuted, isTrue);
    expect(controller.isListening, isFalse);
    expect(controller.micStatusLabel, 'muted');
    expect(speech.cancelCalls, greaterThanOrEqualTo(1));

    final listensWhileMuted = speech.listenCalls;
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(speech.listenCalls, listensWhileMuted);

    await controller.setMuted(false);
    await _until(() => controller.isListening);
    expect(speech.listenCalls, listensWhileMuted + 1);
  });

  test('ending the call releases the microphone, speaker and server session', () async {
    final gateway = _FakeGateway();
    final speech = _FakeSpeech();
    final tts = _FakeTts();
    final controller = VoiceCallController(
      service: gateway,
      speech: speech,
      tts: tts,
    );
    addTearDown(controller.dispose);

    await controller.startCall();
    await _until(() => controller.phase == VoiceCallPhase.listening);
    await controller.endCall();

    expect(controller.phase, VoiceCallPhase.idle);
    expect(controller.isActive, isFalse);
    expect(controller.isListening, isFalse);
    expect(controller.durationLabel, '00:00');
    expect(gateway.finishCalls, 1);
    expect(tts.stopCalls, greaterThanOrEqualTo(1));
  });
}
