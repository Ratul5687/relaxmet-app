import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monerbondhu_wellness/app.dart';
import 'package:monerbondhu_wellness/core/theme.dart';
import 'package:monerbondhu_wellness/data/app_state.dart';
import 'package:monerbondhu_wellness/data/local_store.dart';
import 'package:monerbondhu_wellness/data/wellness_catalog.dart';
import 'package:monerbondhu_wellness/data/wellness_controller.dart';
import 'package:monerbondhu_wellness/data/wellness_session.dart';
import 'package:monerbondhu_wellness/screens/wellness_session_screen.dart';
import 'package:provider/provider.dart';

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

const _shortActivity = WellnessActivity(
  id: 'short',
  titleBn: 'ছোট অনুশীলন',
  titleEn: 'Short practice',
  descriptionBn: 'পরীক্ষার জন্য',
  descriptionEn: 'For tests',
  kind: WellnessKind.breathing,
  phases: [
    WellnessPhase(labelBn: 'শ্বাস নিন', labelEn: 'Breathe in', seconds: 1),
    WellnessPhase(
      labelBn: 'ছাড়ুন',
      labelEn: 'Breathe out',
      seconds: 1,
      breathScale: 0.72,
    ),
  ],
  cycles: 2,
);

void main() {
  test('the session moves through phases and finishes after all cycles', () {
    var completions = 0;
    final session = WellnessSession(
      activity: _shortActivity,
      onCompleted: () => completions++,
    );

    session.start();
    expect(session.phaseIndex, 0);
    expect(session.phaseSecondsLeft, 1);

    session.advance(const Duration(seconds: 1));
    expect(session.phaseIndex, 1);
    expect(session.completedCycles, 0);

    session.advance(const Duration(seconds: 1));
    expect(session.phaseIndex, 0);
    expect(session.completedCycles, 1);
    expect(session.cycleNumber, 2);

    session.advance(const Duration(seconds: 2));
    expect(session.finished, isTrue);
    expect(session.running, isFalse);
    expect(completions, 1);
    expect(session.overallProgress, 1);
  });

  test('pause freezes the session and restart begins again', () {
    final session = WellnessSession(activity: _shortActivity);
    session.start();
    session.advance(const Duration(milliseconds: 400));

    session.pause();
    session.advance(const Duration(seconds: 3));
    expect(session.phaseIndex, 0);
    expect(session.finished, isFalse);

    session.restart();
    expect(session.phaseIndex, 0);
    expect(session.running, isTrue);
    expect(session.cycleNumber, 1);
    expect(session.finished, isFalse);
  });

  test('completed sessions persist locally with minutes and streak', () async {
    final store = MemoryStore();
    var now = DateTime(2026, 12, 19, 9);
    final controller = WellnessController.preview(
      store: store,
      clock: () => now,
    );

    await controller.record(boxBreathing);
    expect(controller.totalSessions, 1);
    expect(controller.totalMinutes, boxBreathing.totalMinutes);
    expect(controller.streak, 1);
    expect(controller.countFor(boxBreathing.id), 1);

    now = DateTime(2026, 12, 20, 8);
    await controller.record(grounding54321);

    final restored = WellnessController.preview(store: store, clock: () => now);
    await restored.initialize();
    expect(restored.totalSessions, 2);
    expect(restored.streak, 2);
    expect(restored.activeDays, 2);
    expect(
      restored.totalSeconds,
      boxBreathing.totalSeconds + grounding54321.totalSeconds,
    );
  });

  test('clearHistory removes stored records', () async {
    final store = MemoryStore();
    final controller = WellnessController.preview(store: store);
    await controller.record(calmBreathing);

    await controller.clearHistory();

    expect(controller.records, isEmpty);
    expect(store.getString(WellnessController.storageKey), isNull);
  });

  test('an activity with no progress is never recorded', () async {
    const empty = WellnessActivity(
      id: 'empty',
      titleBn: 'খালি',
      titleEn: 'Empty',
      descriptionBn: 'কোনো ধাপ নেই',
      descriptionEn: 'No phases',
      kind: WellnessKind.breathing,
      phases: [],
      cycles: 1,
    );
    final controller = WellnessController.preview();

    await controller.record(empty);

    expect(controller.totalSessions, 0);
    expect(controller.records, isEmpty);
  });

  testWidgets('home entry opens the activity list and starts a session', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = await signedInState();
    final wellness = WellnessController.preview();

    await tester.pumpWidget(MonerBondhuApp(state: state, wellness: wellness));
    await tester.tap(find.byKey(const Key('home-wellness-card')));
    await tester.pumpAndSettle();

    expect(find.text('Box breathing'), findsOneWidget);
    expect(find.byKey(const Key('wellness-disclaimer')), findsOneWidget);

    await tester.tap(find.byKey(const Key('wellness-activity-box_breathing')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byKey(const Key('wellness-session-screen')), findsOneWidget);
    expect(find.text('Breathe in'), findsWidgets);

    await tester.tap(find.byKey(const Key('wellness-toggle')));
    await tester.pump();
    expect(find.text('Resume'), findsOneWidget);

    final seconds = tester.widget<Text>(
      find.byKey(const Key('wellness-seconds')),
    );
    await tester.pump(const Duration(seconds: 2));
    expect(
      tester.widget<Text>(find.byKey(const Key('wellness-seconds'))).data,
      seconds.data,
    );

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('backgrounding pauses the timer until the user resumes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(
      () => tester.binding.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      ),
    );

    final state = await signedInState();
    final wellness = WellnessController.preview();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AppState>.value(value: state),
          ChangeNotifierProvider<WellnessController>.value(value: wellness),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const WellnessSessionScreen(activity: boxBreathing),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    expect(find.text('Resume'), findsOneWidget);
    final pausedSeconds = tester
        .widget<Text>(find.byKey(const Key('wellness-seconds')))
        .data;

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Resume'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('wellness-seconds'))).data,
      pausedSeconds,
    );

    await tester.tap(find.byKey(const Key('wellness-toggle')));
    await tester.pump();
    expect(find.text('Pause'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a short session completes and records once', (tester) async {
    tester.view.physicalSize = const Size(900, 2200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = await signedInState();
    final wellness = WellnessController.preview();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AppState>.value(value: state),
          ChangeNotifierProvider<WellnessController>.value(value: wellness),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const WellnessSessionScreen(activity: _shortActivity),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 4300));

    expect(find.byKey(const Key('wellness-complete')), findsOneWidget);
    expect(wellness.totalSessions, 1);
    expect(find.text('Session complete'), findsOneWidget);
  });
}
