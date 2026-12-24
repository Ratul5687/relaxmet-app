import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monerbondhu_wellness/data/app_state.dart';
import 'package:monerbondhu_wellness/data/voice_call_controller.dart';
import 'package:monerbondhu_wellness/screens/voice_call_screen.dart';
import 'package:provider/provider.dart';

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
  });

  testWidgets('voice controls render on mobile and desktop', (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final size in const [Size(390, 844), Size(1200, 900)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(_host(const VoiceCallScreen()));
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
    await tester.pumpWidget(_host(const VoiceCallScreen()));
    await tester.pump();

    expect(find.byKey(const Key('voice-call-screen')), findsOneWidget);
    expect(find.byKey(const Key('voice-call-start')), findsOneWidget);
    expect(find.byKey(const Key('voice-call-end')), findsNothing);
    expect(find.byKey(const Key('voice-call-talk')), findsNothing);
    expect(find.text('প্রস্তুত'), findsOneWidget);
  });
}
