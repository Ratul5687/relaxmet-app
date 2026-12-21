import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monerbondhu_wellness/app.dart';
import 'package:monerbondhu_wellness/data/app_state.dart';
import 'package:monerbondhu_wellness/data/local_store.dart';
import 'package:monerbondhu_wellness/data/mood_controller.dart';

void main() {
  test(
    'mood check-ins persist, upsert per day, and restore on restart',
    () async {
      final store = MemoryStore();
      var now = DateTime(2025, 1, 15, 9, 30);
      final controller = MoodController.preview(store: store, clock: () => now);

      await controller.saveMood(3, note: 'Busy day');
      await controller.saveMood(4, note: 'Better after a walk');

      expect(controller.entries.length, 1);
      expect(controller.today?.level, 4);
      expect(controller.today?.note, 'Better after a walk');

      final restored = MoodController.preview(store: store, clock: () => now);
      await restored.initialize();

      expect(restored.today?.level, 4);
      expect(restored.today?.note, 'Better after a walk');
      expect(restored.isLoading, isFalse);
    },
  );

  test(
    'streak ignores gaps and supports yesterday as the latest entry',
    () async {
      final store = MemoryStore();
      var now = DateTime(2025, 3, 10, 8);
      final controller = MoodController.preview(store: store, clock: () => now);

      await controller.saveMood(3);
      now = DateTime(2025, 3, 9, 8);
      await controller.saveMood(4);
      now = DateTime(2025, 3, 8, 8);
      await controller.saveMood(2);

      now = DateTime(2025, 3, 10, 8);
      final restored = MoodController.preview(store: store, clock: () => now);
      await restored.initialize();
      expect(restored.streak, 3);

      now = DateTime(2025, 3, 11, 8);
      expect(restored.streak, 3);
      now = DateTime(2025, 3, 12, 8);
      expect(restored.streak, 0);
    },
  );

  test(
    'weekly average and 30-day distribution only count real entries',
    () async {
      final store = MemoryStore();
      var now = DateTime(2025, 5, 20, 10);
      final controller = MoodController.preview(store: store, clock: () => now);

      expect(controller.averageForLast(7), isNull);
      expect(controller.countForLast(30), 0);

      await controller.saveMood(5);
      now = DateTime(2025, 5, 18, 10);
      await controller.saveMood(3);
      now = DateTime(2025, 5, 20, 10);

      expect(controller.averageForLast(7), 4.0);
      expect(controller.countForLast(7), 2);
      final distribution = controller.distributionForLast(30);
      expect(distribution[3], 1);
      expect(distribution[5], 1);
      expect(distribution[1], 0);
    },
  );

  test('invalid mood levels are rejected without touching history', () async {
    final controller = MoodController.preview();

    await controller.saveMood(0);
    await controller.saveMood(6);
    await controller.saveMood(-3);

    expect(controller.entries, isEmpty);
    expect(controller.today, isNull);

    await controller.saveMood(1);
    expect(controller.entries.length, 1);
    expect(controller.today?.level, 1);
  });

  testWidgets('saving a mood updates the check-in and history', (tester) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = AppState.preview();
    await state.setLanguage('en', markSelected: true);
    await state.completeOnboarding();
    await state.register(
      name: 'Amina Rahman',
      email: 'amina@example.com',
      password: 'safe123',
    );
    final moods = MoodController.preview();

    await tester.pumpWidget(MonerBondhuApp(state: state, moods: moods));
    await tester.tap(find.byKey(const Key('tab-mood')));
    await tester.pumpAndSettle();

    expect(find.text('How do you feel today?'), findsOneWidget);
    expect(find.byKey(const Key('mood-empty')), findsOneWidget);

    await tester.tap(find.byKey(const Key('mood-option-4')));
    await tester.enterText(
      find.byKey(const Key('mood-note')),
      'Calmer after breathing',
    );
    await tester.tap(find.byKey(const Key('mood-save')));
    await tester.pumpAndSettle();

    expect(moods.today?.level, 4);
    expect(find.byKey(const Key('mood-saved-label')), findsOneWidget);
    expect(find.textContaining('Good'), findsWidgets);
    expect(find.text('Calmer after breathing'), findsWidgets);
    expect(find.byKey(const Key('mood-empty')), findsNothing);
  });
}
