import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monerbondhu_wellness/app.dart';
import 'package:monerbondhu_wellness/data/app_state.dart';

void main() {
  testWidgets('language selection and onboarding reach registration', (
    tester,
  ) async {
    final state = AppState.preview();
    await tester.pumpWidget(MonerBondhuApp(state: state));

    expect(find.byKey(const Key('language-title')), findsOneWidget);
    await tester.tap(find.byKey(const Key('language-en')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('language-continue')));
    await tester.pumpAndSettle();

    expect(find.text('Your mind, your story'), findsOneWidget);
    await tester.tap(find.byKey(const Key('onboarding-next')));
    await tester.pumpAndSettle();
    expect(find.text('Small acts of care, every day'), findsOneWidget);
    await tester.tap(find.byKey(const Key('onboarding-next')));
    await tester.pumpAndSettle();
    expect(find.text('Your privacy, your control'), findsOneWidget);
    await tester.tap(find.byKey(const Key('onboarding-next')));
    await tester.pumpAndSettle();

    expect(find.text('Create your safe space'), findsOneWidget);
    expect(find.byKey(const Key('auth-submit')), findsOneWidget);
  });

  testWidgets('new device account reaches the home foundation', (tester) async {
    final state = AppState.preview();
    await state.setLanguage('en', markSelected: true);
    await state.completeOnboarding();
    await tester.pumpWidget(MonerBondhuApp(state: state));

    await tester.enterText(find.byKey(const Key('auth-name')), 'Amina Rahman');
    await tester.enterText(
      find.byKey(const Key('auth-email')),
      'amina@example.com',
    );
    await tester.enterText(find.byKey(const Key('auth-password')), 'safe123');
    await tester.enterText(
      find.byKey(const Key('auth-confirm-password')),
      'safe123',
    );
    await tester.ensureVisible(find.byKey(const Key('auth-submit')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('auth-submit')));
    await tester.pumpAndSettle();

    expect(find.text('Good morning, Amina Rahman'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const Key('home-session-status')),
      220,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byKey(const Key('home-session-status')), findsOneWidget);
    expect(state.isAuthenticated, isTrue);
    expect(state.isGuest, isFalse);
  });

  testWidgets('guest entry works without claiming an online account', (
    tester,
  ) async {
    final state = AppState.preview();
    await state.setLanguage('en', markSelected: true);
    await state.completeOnboarding();
    await tester.pumpWidget(MonerBondhuApp(state: state));

    await tester.ensureVisible(find.byKey(const Key('guest-entry')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('guest-entry')));
    await tester.pumpAndSettle();

    expect(find.text('Good morning, Guest'), findsOneWidget);
    expect(state.isGuest, isTrue);
    await tester.scrollUntilVisible(
      find.textContaining('You are browsing as a guest.'),
      220,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('You are browsing as a guest.'), findsOneWidget);
  });
}
