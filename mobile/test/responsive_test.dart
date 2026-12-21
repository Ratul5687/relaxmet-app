import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monerbondhu_wellness/app.dart';
import 'package:monerbondhu_wellness/data/app_state.dart';
import 'package:monerbondhu_wellness/data/companion_controller.dart';

Future<AppState> _signedInState() async {
  final state = AppState.preview();
  await state.setLanguage('en', markSelected: true);
  await state.completeOnboarding();
  await state.register(
    name: 'Amina Rahman',
    email: 'amina@example.com',
    password: 'safe123',
  );
  return state;
}

void _expectNoException(WidgetTester tester, String surface) {
  final exception = tester.takeException();
  expect(exception, isNull, reason: '$surface: $exception');
}

Future<void> _openFromHome(WidgetTester tester, Key key) async {
  await tester.scrollUntilVisible(
    find.byKey(key),
    180,
    scrollable: find
        .descendant(
          of: find.byKey(const Key('home-scroll-view')),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await tester.tap(find.byKey(key));
  await tester.pumpAndSettle();
}

Future<void> _goBack(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Back').last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'primary tabs stay responsive at compact, phone and tablet sizes',
    (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final state = await _signedInState();

      for (final size in const [
        Size(320, 640),
        Size(390, 844),
        Size(600, 960),
      ]) {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        await tester.pumpWidget(MonerBondhuApp(state: state));
        await tester.pumpAndSettle();
        _expectNoException(tester, 'Home at $size');

        for (final tab in const ['mood', 'audio', 'saved', 'profile', 'home']) {
          await tester.tap(find.byKey(Key('tab-$tab')));
          await tester.pumpAndSettle();
          _expectNoException(tester, '$tab at $size');
        }
      }
    },
  );

  testWidgets('secondary routes and back navigation work on a compact phone', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final state = await _signedInState();
    await tester.pumpWidget(MonerBondhuApp(state: state));
    await tester.pumpAndSettle();

    await _openFromHome(tester, const Key('home-companion-card'));
    expect(find.byKey(const Key('companion-screen')), findsOneWidget);
    _expectNoException(tester, 'Companion');
    await _goBack(tester);

    await _openFromHome(tester, const Key('home-doctors-tile'));
    expect(find.byKey(const Key('doctors-screen')), findsOneWidget);
    _expectNoException(tester, 'Doctors');
    await _goBack(tester);

    await _openFromHome(tester, const Key('home-pharmacy-tile'));
    expect(find.byKey(const Key('pharmacy-screen')), findsOneWidget);
    _expectNoException(tester, 'Pharmacy');
    await _goBack(tester);

    await _openFromHome(tester, const Key('home-wellness-card'));
    expect(find.byKey(const Key('wellness-screen')), findsOneWidget);
    _expectNoException(tester, 'Wellness');
    await tester.scrollUntilVisible(
      find.byKey(const Key('wellness-activity-box_breathing')),
      180,
    );
    await tester.ensureVisible(
      find.byKey(const Key('wellness-activity-box_breathing')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('wellness-activity-box_breathing')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byKey(const Key('wellness-session-screen')), findsOneWidget);
    _expectNoException(tester, 'Wellness session');
    await _goBack(tester);
    await _goBack(tester);

    await tester.tap(find.byKey(const Key('tab-audio')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const Key('audio-track-night_rest')),
      180,
      scrollable: find
          .descendant(
            of: find.byKey(const Key('audio-scroll-view')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.ensureVisible(find.byKey(const Key('audio-track-night_rest')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('audio-track-night_rest')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('audio-player-screen')), findsOneWidget);
    _expectNoException(tester, 'Audio player');
    await tester.tap(find.byKey(const Key('player-close')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('tab-profile')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const Key('profile-premium-tile')),
      180,
      scrollable: find.descendant(
        of: find.byKey(const Key('profile-scroll-view')),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.ensureVisible(find.byKey(const Key('profile-premium-tile')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-premium-tile')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('premium-screen')), findsOneWidget);
    _expectNoException(tester, 'Premium');
    await _goBack(tester);

    await tester.scrollUntilVisible(
      find.byKey(const Key('profile-settings-tile')),
      180,
      scrollable: find.descendant(
        of: find.byKey(const Key('profile-scroll-view')),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.ensureVisible(find.byKey(const Key('profile-settings-tile')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-settings-tile')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('settings-screen')), findsOneWidget);
    _expectNoException(tester, 'Settings');
  });

  testWidgets('Bengali tabs remain stable across display densities', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final state = await _signedInState();
    await state.setLanguage('bn');

    for (final config in const [
      (Size(320, 640), 1.0),
      (Size(360, 740), 2.0),
      (Size(390, 844), 3.0),
    ]) {
      final logicalSize = config.$1;
      final density = config.$2;
      tester.view.devicePixelRatio = density;
      tester.view.physicalSize = Size(
        logicalSize.width * density,
        logicalSize.height * density,
      );
      await tester.pumpWidget(MonerBondhuApp(state: state));
      await tester.pumpAndSettle();
      _expectNoException(tester, 'Bengali Home at $logicalSize, $density×');

      for (final tab in const ['mood', 'audio', 'saved', 'profile', 'home']) {
        await tester.tap(find.byKey(Key('tab-$tab')));
        await tester.pumpAndSettle();
        _expectNoException(tester, 'Bengali $tab at $logicalSize, $density×');
      }
    }
  });

  testWidgets('Companion stays usable with the compact keyboard open', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    tester.view.viewInsets = FakeViewPadding(bottom: 280);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    final state = await _signedInState();
    final companion = CompanionController.preview();
    await tester.pumpWidget(MonerBondhuApp(state: state, companion: companion));
    await tester.pumpAndSettle();
    await _openFromHome(tester, const Key('home-companion-card'));

    await tester.tap(find.byKey(const Key('companion-input')));
    await tester.enterText(
      find.byKey(const Key('companion-input')),
      'Keyboard layout test',
    );
    await tester.pumpAndSettle();
    _expectNoException(tester, 'Companion keyboard');

    await tester.tap(find.byKey(const Key('companion-send')));
    await tester.pumpAndSettle();
    expect(companion.messages.length, 2);
    expect(companion.messages.first.text, 'Keyboard layout test');
    _expectNoException(tester, 'Companion send with keyboard');
  });

  testWidgets('Auth validation stays responsive with the keyboard open', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    final state = AppState.preview();
    await state.setLanguage('en', markSelected: true);
    await state.completeOnboarding();
    await tester.pumpWidget(MonerBondhuApp(state: state));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('auth-name')));
    tester.view.viewInsets = FakeViewPadding(bottom: 280);
    await tester.pumpAndSettle();
    _expectNoException(tester, 'Auth keyboard');

    await tester.ensureVisible(find.byKey(const Key('auth-submit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('auth-submit')));
    await tester.pumpAndSettle();
    _expectNoException(tester, 'Auth validation with keyboard');
  });
}
