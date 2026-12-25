import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monerbondhu_wellness/app.dart';
import 'package:monerbondhu_wellness/data/ai_companion_service.dart';
import 'package:monerbondhu_wellness/data/app_state.dart';
import 'package:monerbondhu_wellness/data/audio_catalog.dart';
import 'package:monerbondhu_wellness/data/audio_controller.dart';
import 'package:monerbondhu_wellness/data/companion_controller.dart';
import 'package:monerbondhu_wellness/data/local_store.dart';

Future<AppState> signedInState({String language = 'en'}) async {
  final state = AppState.preview();
  await state.setLanguage(language, markSelected: true);
  await state.completeOnboarding();
  await state.register(
    name: 'Amina Rahman',
    email: 'amina@example.com',
    password: 'safe123',
  );
  return state;
}

class _ControllableStore implements LocalStore {
  final values = <String, String>{};
  Future<void>? writeBarrier;
  Completer<void>? writeStarted;
  Object? writeError;

  @override
  String? getString(String key) => values[key];

  @override
  Future<void> setString(String key, String value) async {
    writeStarted?.complete();
    final barrier = writeBarrier;
    if (barrier != null) await barrier;
    final failure = writeError;
    if (failure != null) throw failure;
    values[key] = value;
  }

  @override
  Future<void> remove(String key) async {
    values.remove(key);
  }

  @override
  Future<void> clear() async {
    values.clear();
  }
}

class FakeAiGateway implements AiCompanionGateway {
  AiCompanionFailure? availabilityError;
  String? lastMode;
  String? lastConversationId;
  String? audioTrackId = 'sleep_track_1';
  int sendCalls = 0;
  int deleteCalls = 0;
  final List<String?> conversationIds = <String?>[];

  @override
  Future<AiAvailability> getAvailability() async {
    final error = availabilityError;
    if (error != null) throw error;
    return const AiAvailability(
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
  }

  @override
  Future<AiCompanionReply> send({
    required String message,
    String? conversationId,
    String mode = 'text',
  }) async {
    sendCalls++;
    lastMode = mode;
    lastConversationId = conversationId;
    conversationIds.add(conversationId);
    return AiCompanionReply(
      reply: 'A real Gemini reply',
      conversationId: 'cloud-1',
      audioTrackId: audioTrackId,
    );
  }

  @override
  Future<List<AiConversationSummary>> listConversations() async =>
      const <AiConversationSummary>[];

  @override
  Future<List<AiStoredMessage>> loadConversation(String conversationId) async =>
      const <AiStoredMessage>[];

  @override
  Future<void> deleteConversation(String conversationId) async {
    deleteCalls++;
  }

  @override
  Future<AiVoiceSession> startVoiceCall() async =>
      const AiVoiceSession(callId: 'call-1', maxDurationSeconds: 300);

  @override
  Future<void> finishVoiceCall(String callId) async {}
}

void main() {
  test('an ordinary message gets a supportive, non-crisis reply', () async {
    final controller = CompanionController.preview();

    await controller.send('আমার অনেক চাপ লাগছে', bengali: true);

    expect(controller.messages.length, 2);
    expect(controller.messages.first.isUser, isTrue);
    final reply = controller.messages.last;
    expect(reply.isUser, isFalse);
    expect(reply.crisis, isFalse);
    expect(reply.text, isNotEmpty);
    expect(controller.hasCrisisWarning, isFalse);
  });

  test('rapid sends cannot duplicate a pending conversation turn', () async {
    final started = Completer<void>();
    final gate = Completer<void>();
    final store = _ControllableStore()
      ..writeStarted = started
      ..writeBarrier = gate.future;
    final controller = CompanionController.preview(store: store);

    final first = controller.send('Hello', bengali: false);
    await started.future;
    expect(controller.isSending, isTrue);

    await controller.send('Duplicate while saving', bengali: false);
    expect(controller.messages.length, 2);

    gate.complete();
    await first;
    expect(controller.isSending, isFalse);
    expect(controller.messages.length, 2);
  });

  test(
    'a local write failure is reported without destroying chat state',
    () async {
      final store = _ControllableStore()..writeError = StateError('disk full');
      final controller = CompanionController.preview(store: store);

      await controller.send('I feel stressed', bengali: false);

      expect(controller.messages.length, 2);
      expect(controller.isSending, isFalse);
      expect(controller.persistenceFailed, isTrue);
    },
  );

  test(
    'available AI returns a real cloud reply and keeps its conversation ID',
    () async {
      final gateway = FakeAiGateway();
      final controller = CompanionController(
        store: MemoryStore(),
        service: gateway,
      );
      await controller.initialize();
      await controller.grantCloudConsent();

      await controller.send('I feel stressed', bengali: false);

      expect(controller.availability, CompanionAvailability.available);
      expect(controller.messages.last.text, 'A real Gemini reply');
      expect(controller.messages.last.offline, isFalse);
      expect(controller.activeConversationId, 'cloud-1');
      expect(controller.recommendedAudioId, 'sleep_track_1');
      expect(gateway.lastMode, 'text');
      expect(gateway.lastConversationId, isNull);
    },
  );

  test('cloud AI stays off until the user consents', () async {
    final gateway = FakeAiGateway();
    final controller = CompanionController(
      store: MemoryStore(),
      service: gateway,
    );
    await controller.initialize();
    expect(controller.availability, CompanionAvailability.consentRequired);

    await controller.send('I feel stressed', bengali: false);

    expect(gateway.sendCalls, 0);
    expect(controller.messages.last.offline, isTrue);

    await controller.grantCloudConsent();
    await controller.send('I feel stressed', bengali: false);

    expect(gateway.sendCalls, 1);
    expect(controller.messages.last.offline, isFalse);

    await controller.revokeCloudConsent();
    expect(controller.availability, CompanionAvailability.consentRequired);
    expect(controller.canUseVoice, isFalse);
  });

  test(
    'setup failure is explicit and the fallback is labelled offline',
    () async {
      final gateway = FakeAiGateway()
        ..availabilityError = const AiCompanionFailure(
          AiFailureKind.setupRequired,
          'Missing server secret',
        );
      final controller = CompanionController(
        store: MemoryStore(),
        service: gateway,
      );
      await controller.initialize();
      await controller.send('I feel stressed', bengali: false);

      expect(controller.availability, CompanionAvailability.setupRequired);
      expect(controller.messages.last.offline, isTrue);
      expect(gateway.sendCalls, 0);
    },
  );

  test(
    'new conversation clears the active cloud ID without deleting history',
    () async {
      final gateway = FakeAiGateway();
      final controller = CompanionController(
        store: MemoryStore(),
        service: gateway,
      );
      await controller.initialize();
      await controller.grantCloudConsent();
      await controller.send('Hello', bengali: false);

      await controller.startNewConversation();
      await controller.send('A new topic', bengali: false);

      expect(controller.activeConversationId, 'cloud-1');
      expect(gateway.deleteCalls, 0);
      expect(gateway.conversationIds, <String?>[null, null]);
    },
  );

  test('Bengali danger phrases trigger emergency guidance', () async {
    final controller = CompanionController.preview();

    await controller.send('আমার আর বাঁচতে চাই না', bengali: true);

    final reply = controller.messages.last;
    expect(reply.crisis, isTrue);
    expect(reply.text, contains('৯৯৯'));
    expect(controller.hasCrisisWarning, isTrue);
  });

  test('English danger phrases trigger emergency guidance', () async {
    final controller = CompanionController.preview();

    await controller.send('I want to die tonight', bengali: false);

    final reply = controller.messages.last;
    expect(reply.crisis, isTrue);
    expect(reply.text, contains('999'));
    expect(reply.text.toLowerCase(), contains('trust'));
  });

  test('chat history persists locally across restarts', () async {
    final store = MemoryStore();
    final first = CompanionController.preview(store: store);
    await first.send('একা লাগছে', bengali: true);

    final second = CompanionController.preview(store: store);
    await second.initialize();

    expect(second.messages.length, 2);
    expect(second.messages.first.text, 'একা লাগছে');
    expect(second.messages.last.text, first.messages.last.text);
  });

  test('clearHistory removes stored messages', () async {
    final store = MemoryStore();
    final controller = CompanionController.preview(store: store);
    await controller.send('ঘুম আসছে না', bengali: true);

    await controller.clearHistory();

    expect(controller.messages, isEmpty);
    expect(store.getString(CompanionController.storageKey), isNull);
  });

  test('a different local profile clears the previous profile chat', () async {
    final store = MemoryStore();
    await store.setString(
      CompanionController.storageKey,
      '[{"id":"1","author":"user","text":"private","createdAt":"2026-01-01T00:00:00.000Z","crisis":false,"offline":false}]',
    );
    await store.setString(CompanionController.conversationKey, 'cloud-old');
    final controller = CompanionController(
      store: store,
      service: FakeAiGateway(),
      profileResetter: () async => true,
    );

    await controller.initialize();

    expect(controller.messages, isEmpty);
    expect(controller.activeConversationId, isEmpty);
    expect(store.getString(CompanionController.conversationKey), isNull);
  });

  testWidgets('a recommendation opens the existing player with a real track', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = await signedInState();
    final audio = AudioController.preview();
    final gateway = FakeAiGateway()..audioTrackId = 'night_rest';
    final companion = CompanionController(
      store: MemoryStore(),
      service: gateway,
    );
    await companion.initialize();
    await companion.grantCloudConsent();
    await companion.send('I cannot sleep', bengali: false);

    await tester.pumpWidget(
      RelaxMetApp(state: state, audio: audio, companion: companion),
    );
    await tester.tap(find.byKey(const Key('home-companion-card')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('companion-audio-recommendation')),
      findsOneWidget,
    );
    expect(find.text('Night rest'), findsOneWidget);

    await tester.tap(find.byKey(const Key('companion-audio-recommendation')));
    await tester.pumpAndSettle();

    expect(audio.current?.id, 'night_rest');
    expect(find.byKey(const Key('audio-player-screen')), findsOneWidget);
  });

  testWidgets('a deleted track is never offered as a recommendation', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = await signedInState();
    final audio = AudioController.preview();
    final companion = CompanionController(
      store: MemoryStore(),
      service: FakeAiGateway()..audioTrackId = 'deleted_track',
    );
    await companion.initialize();
    await companion.grantCloudConsent();
    await companion.send('I cannot sleep', bengali: false);

    await tester.pumpWidget(
      RelaxMetApp(state: state, audio: audio, companion: companion),
    );
    await tester.tap(find.byKey(const Key('home-companion-card')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('companion-audio-recommendation')),
      findsNothing,
    );
  });

  testWidgets('a premium track is shown locked and never plays', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = await signedInState();
    final audio = AudioController.preview();
    final companion = CompanionController(
      store: MemoryStore(),
      service: FakeAiGateway()..audioTrackId = 'premium_track',
    );
    await companion.initialize();
    await companion.grantCloudConsent();
    await companion.send('I cannot sleep', bengali: false);

    await tester.pumpWidget(
      RelaxMetApp(state: state, audio: audio, companion: companion),
    );
    await tester.tap(find.byKey(const Key('home-companion-card')));
    await tester.pumpAndSettle();

    // The app syncs remote content after startup, so publish it on the live
    // controller exactly as the remote audio library would.
    audio.setRemoteTracks(const [
      AudioTrack(
        id: 'premium_track',
        titleBn: 'প্রিমিয়াম ঘুম',
        titleEn: 'Premium sleep',
        descriptionBn: 'প্রিমিয়াম ট্র্যাক।',
        descriptionEn: 'A premium track.',
        category: AudioCategory.sleep,
        duration: Duration(seconds: 60),
        assetPath: '',
        audioUrl: 'https://example.com/premium.mp3',
        premium: true,
        demo: false,
      ),
    ]);
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('companion-audio-recommendation')),
      findsOneWidget,
    );
    expect(find.text('Premium sleep'), findsOneWidget);

    await tester.tap(find.byKey(const Key('companion-audio-recommendation')));
    await tester.pumpAndSettle();

    expect(audio.current?.id, isNot('premium_track'));
    expect(find.byKey(const Key('audio-player-screen')), findsNothing);
  });

  testWidgets('home entry opens the companion and sends a message', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = await signedInState();
    final companion = CompanionController.preview();

    await tester.pumpWidget(RelaxMetApp(state: state, companion: companion));
    await tester.tap(find.byKey(const Key('home-companion-card')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('companion-demo-banner')), findsOneWidget);
    expect(find.byKey(const Key('companion-welcome')), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('companion-input')),
      'I feel lonely today',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('companion-send')));
    await tester.pumpAndSettle();

    expect(companion.messages.length, 2);
    expect(find.text('I feel lonely today'), findsOneWidget);
    expect(find.byKey(const Key('companion-crisis-card')), findsNothing);
  });

  testWidgets('a crisis message shows the emergency card', (tester) async {
    tester.view.physicalSize = const Size(900, 2200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = await signedInState();
    final companion = CompanionController.preview();

    await tester.pumpWidget(RelaxMetApp(state: state, companion: companion));
    await tester.tap(find.byKey(const Key('home-companion-card')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('companion-input')),
      'I want to die',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('companion-send')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('companion-crisis-card')), findsOneWidget);
    expect(find.byKey(const Key('companion-call-999')), findsOneWidget);
    expect(companion.hasCrisisWarning, isTrue);
  });

  testWidgets('the composer stays editable for typing, selection and multiline', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = await signedInState();
    final companion = CompanionController.preview();

    await tester.pumpWidget(RelaxMetApp(state: state, companion: companion));
    await tester.tap(find.byKey(const Key('home-companion-card')));
    await tester.pumpAndSettle();

    final finder = find.byKey(const Key('companion-input'));
    final field = tester.widget<TextField>(finder);
    expect(field.enabled, isTrue, reason: 'the box must never be disabled');
    expect(field.readOnly, isFalse);
    expect(field.enableInteractiveSelection, isTrue);
    expect(field.keyboardType, TextInputType.multiline);
    expect(field.textInputAction, TextInputAction.newline);
    expect(field.minLines, 1);
    expect(field.maxLines, 5);

    const typed =
        'আজ আমার মন ভালো নেই\n'
        'Ami onek overthinking kortesi\n'
        'Give me advice to improve my confidence';
    await tester.enterText(finder, typed);
    await tester.pump();
    final controller = tester.widget<TextField>(finder).controller!;
    expect(controller.text, typed);
    expect(controller.text.split('\n').length, 3);

    controller.selection = const TextSelection(baseOffset: 0, extentOffset: 5);
    expect(controller.selection.baseOffset, 0);
    expect(controller.selection.extentOffset, 5);

    final send = tester.widget<FilledButton>(
      find.byKey(const Key('companion-send')),
    );
    expect(send.onPressed, isNotNull);

    await tester.enterText(finder, '');
    await tester.pump();
    final emptySend = tester.widget<FilledButton>(
      find.byKey(const Key('companion-send')),
    );
    expect(emptySend.onPressed, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tapping the composer focuses it and opens the keyboard', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = await signedInState();
    await tester.pumpWidget(
      RelaxMetApp(state: state, companion: CompanionController.preview()),
    );
    await tester.tap(find.byKey(const Key('home-companion-card')));
    await tester.pumpAndSettle();

    expect(tester.testTextInput.isVisible, isFalse);

    await tester.tap(find.byKey(const Key('companion-input')));
    await tester.pump();

    final field = tester.widget<TextField>(
      find.byKey(const Key('companion-input')),
    );
    expect(field.focusNode!.hasFocus, isTrue);
    expect(tester.testTextInput.isVisible, isTrue);

    // Bangla dictation lives next to the field and never auto-sends.
    expect(find.byKey(const Key('companion-dictate')), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('companion-input')),
      'আজ অনেক চাপ লাগছে',
    );
    await tester.pump();
    expect(find.text('আজ অনেক চাপ লাগছে'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
