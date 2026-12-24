import 'package:flutter_test/flutter_test.dart';
import 'package:monerbondhu_wellness/data/ai_companion_service.dart';
import 'package:monerbondhu_wellness/data/voice_call_controller.dart';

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
    return AiCompanionReply(reply: reply, conversationId: 'conv-voice-1');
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
      const AiVoiceSession(callId: 'call-voice', maxDurationSeconds: 300);

  @override
  Future<void> finishVoiceCall(String callId) async {
    finishCalls++;
  }
}

/// Stands in for the device recognizer: it records when listening starts and
/// lets the test push a final transcript exactly like Android does.
class _FakeSpeech implements VoiceSpeech {
  void Function(String status)? _status;
  void Function(String words, bool finalResult)? _results;
  int listenCalls = 0;
  int cancelCalls = 0;
  String? lastLocale;

  @override
  Future<bool> initialize({
    required void Function(String status) onStatus,
    required void Function(String errorMessage) onError,
  }) async {
    _status = onStatus;
    return true;
  }

  @override
  Future<List<String>> locales() async => const <String>['bn_BD'];

  @override
  Future<void> listen({
    required void Function(String words, bool finalResult) onResult,
    String? localeId,
  }) async {
    listenCalls++;
    _results = onResult;
    lastLocale = localeId;
    _status?.call('listening');
  }

  @override
  Future<void> cancel() async {
    cancelCalls++;
  }

  /// Simulates the user finishing a sentence.
  void hear(String words) => _results?.call(words, true);
}

class _FakeSpeaker implements VoiceSpeaker {
  final List<String> spoken = <String>[];
  int stopCalls = 0;

  @override
  Future<String> prepare({required bool bengali}) async =>
      bengali ? 'bn-BD' : 'en-US';

  @override
  Future<void> speak(String text) async => spoken.add(text);

  @override
  Future<void> stop() async => stopCalls++;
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
    final speaker = _FakeSpeaker();
    final controller = VoiceCallController(
      service: _FakeGateway(),
      speech: speech,
      speaker: speaker,
    );
    addTearDown(controller.dispose);

    await controller.startCall();
    await _until(() => controller.phase == VoiceCallPhase.listening);

    expect(speaker.spoken.first, contains('হ্যালো'));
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
    final speaker = _FakeSpeaker();
    final controller = VoiceCallController(
      service: gateway,
      speech: speech,
      speaker: speaker,
    );
    addTearDown(controller.dispose);

    await controller.startCall();
    await _until(() => controller.phase == VoiceCallPhase.listening);

    speech.hear('আজ আমার মন ভালো নেই');
    await _until(() => gateway.sendCalls == 1);
    expect(gateway.lastMode, 'voice');
    await _until(() => speaker.spoken.contains(gateway.reply));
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
    final speaker = _FakeSpeaker();
    final controller = VoiceCallController(
      service: _FakeGateway(),
      speech: speech,
      speaker: speaker,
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
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(speech.listenCalls, listensWhileMuted);

    await controller.setMuted(false);
    await _until(() => controller.isListening);
    expect(speech.listenCalls, listensWhileMuted + 1);
  });

  test('ending the call releases the microphone, speaker and server session', () async {
    final gateway = _FakeGateway();
    final speech = _FakeSpeech();
    final speaker = _FakeSpeaker();
    final controller = VoiceCallController(
      service: gateway,
      speech: speech,
      speaker: speaker,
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
    expect(speaker.stopCalls, greaterThanOrEqualTo(1));
  });
}
