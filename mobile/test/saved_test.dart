import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monerbondhu_wellness/app.dart';
import 'package:monerbondhu_wellness/data/app_state.dart';
import 'package:monerbondhu_wellness/data/audio_catalog.dart';
import 'package:monerbondhu_wellness/data/audio_controller.dart';
import 'package:monerbondhu_wellness/data/wellness_catalog.dart';
import 'package:monerbondhu_wellness/data/wellness_controller.dart';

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

void main() {
  testWidgets('saved tab shows honest empty states', (tester) async {
    tester.view.physicalSize = const Size(900, 2200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = await signedInState();
    await tester.pumpWidget(MonerBondhuApp(state: state));

    await tester.tap(find.byKey(const Key('tab-saved')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('saved-empty-audio')), findsOneWidget);
    expect(find.byKey(const Key('saved-empty-wellness')), findsOneWidget);
  });

  testWidgets('saved tab lists favourite audio and completed practices', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = await signedInState();
    final audio = AudioController.preview();
    await audio.toggleFavorite(demoAudioCatalog.first);
    final wellness = WellnessController.preview();
    await wellness.record(boxBreathing);

    await tester.pumpWidget(
      MonerBondhuApp(state: state, audio: audio, wellness: wellness),
    );
    await tester.tap(find.byKey(const Key('tab-saved')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('saved-audio-calm_breeze')), findsOneWidget);
    expect(find.text('Calm breeze'), findsOneWidget);
    expect(find.text('Box breathing'), findsOneWidget);
    expect(find.byKey(const Key('saved-empty-audio')), findsNothing);
    expect(find.byKey(const Key('saved-empty-wellness')), findsNothing);
  });
}
