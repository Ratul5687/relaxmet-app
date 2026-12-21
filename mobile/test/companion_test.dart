import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monerbondhu_wellness/app.dart';
import 'package:monerbondhu_wellness/data/app_state.dart';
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

  testWidgets('home entry opens the companion and sends a message', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = await signedInState();
    final companion = CompanionController.preview();

    await tester.pumpWidget(MonerBondhuApp(state: state, companion: companion));
    await tester.tap(find.byKey(const Key('home-companion-card')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('companion-demo-banner')), findsOneWidget);
    expect(find.byKey(const Key('companion-welcome')), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('companion-input')),
      'I feel lonely today',
    );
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

    await tester.pumpWidget(MonerBondhuApp(state: state, companion: companion));
    await tester.tap(find.byKey(const Key('home-companion-card')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('companion-input')),
      'I want to die',
    );
    await tester.tap(find.byKey(const Key('companion-send')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('companion-crisis-card')), findsOneWidget);
    expect(find.byKey(const Key('companion-call-999')), findsOneWidget);
    expect(companion.hasCrisisWarning, isTrue);
  });
}
