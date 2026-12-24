import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monerbondhu_wellness/data/ai_companion_service.dart';
import 'package:monerbondhu_wellness/data/app_state.dart';
import 'package:monerbondhu_wellness/data/voice_call_controller.dart';
import 'package:monerbondhu_wellness/screens/voice_call_screen.dart';
import 'package:provider/provider.dart';

class _VoiceGateway implements AiCompanionGateway {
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
  }) async => const AiCompanionReply(reply: 'ok', conversationId: 'c1');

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
      const AiVoiceSession(callId: 'call-1', maxVoiceDurationSeconds: 300);

  @override
  Future<void> finishVoiceCall(String callId) async {}
}

/// Counts automatic starts without needing a real microphone.
class _CountingController extends VoiceCallController {
  _CountingController() : super(service: _VoiceGateway());

  int starts = 0;

  @override
  Future<void> startCall() async {
    starts++;
    await super.startCall();
  }
}

Widget _host(Widget child) => ChangeNotifierProvider<AppState>.value(
  value: AppState.preview(),
  child: MaterialApp(
    locale: const Locale('bn'),
    supportedLocales: const [Locale('bn'), Locale('en')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: child,
  ),
);

void main() {
  test('the call session starts idle with a zero duration', () {
    final controller = VoiceCallController();
    addTearDown(controller.dispose);

    expect(controller.isActive, isFalse);
    expect(controller.phase, VoiceCallPhase.idle);
    expect(controller.durationLabel, '00:00');
    expect(controller.error, isNull);
    expect(controller.isMuted, isFalse);
    expect(controller.isListening, isFalse);
  });

  test('the greeting matches the app language', () {
    final controller = VoiceCallController();
    addTearDown(controller.dispose);
    expect(controller.greeting, contains('হ্যালো'));

    controller.setBengali(false);
    expect(controller.greeting, contains('Hello'));
  });

  testWidgets('voice controls render on mobile and desktop', (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final size in const [Size(390, 844), Size(1200, 900)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(
        _host(const VoiceCallScreen(autoStart: false)),
      );
      await tester.pump();

      expect(find.byKey(const Key('voice-call-start')), findsOneWidget);
      expect(find.byKey(const Key('voice-call-screen')), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'Voice UI at $size');
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('idle voice screen shows Start call and no End call', (
    tester,
  ) async {
    await tester.pumpWidget(_host(const VoiceCallScreen(autoStart: false)));
    await tester.pump();

    expect(find.byKey(const Key('voice-call-screen')), findsOneWidget);
    expect(find.byKey(const Key('voice-call-start')), findsOneWidget);
    expect(find.byKey(const Key('voice-call-end')), findsNothing);
    expect(find.byKey(const Key('voice-call-mute')), findsNothing);
    // The push-to-talk control is gone for good.
    expect(find.byKey(const Key('voice-call-talk')), findsNothing);
    expect(find.text('প্রস্তুত'), findsOneWidget);
  });

  testWidgets('opening the voice screen connects the call automatically', (
    tester,
  ) async {
    final controller = _CountingController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(_host(VoiceCallScreen(controller: controller)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(controller.starts, 1, reason: 'one tap must open the call');
    expect(tester.takeException(), isNull);
  });
}
