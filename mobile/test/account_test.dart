import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monerbondhu_wellness/app.dart';
import 'package:monerbondhu_wellness/data/app_state.dart';
import 'package:monerbondhu_wellness/data/local_store.dart';

Future<AppState> signedInState({LocalStore? store}) async {
  final state = AppState.preview(store: store);
  await state.setLanguage('en', markSelected: true);
  await state.completeOnboarding();
  await state.register(
    name: 'Amina Rahman',
    email: 'amina@example.com',
    password: 'safe123',
  );
  return state;
}

void main() {
  test('profile name updates local session and stored credential', () async {
    final credentials = MemoryCredentialStore();
    final state = AppState.preview(credentials: credentials);
    await state.register(
      name: 'Amina Rahman',
      email: 'amina@example.com',
      password: 'safe123',
    );

    final result = await state.updateProfile(name: 'Amina R. Chowdhury');

    expect(result, isNull);
    expect(state.displayName, 'Amina R. Chowdhury');
    expect(
      credentials.values['amina@example.com'],
      contains('Amina R. Chowdhury'),
    );

    await state.logout();
    await state.login(email: 'amina@example.com', password: 'safe123');
    expect(state.displayName, 'Amina R. Chowdhury');
  });

  test('notification preferences persist across restarts', () async {
    final store = MemoryStore();
    final state = AppState.preview(store: store);
    await state.register(
      name: 'Amina Rahman',
      email: 'amina@example.com',
      password: 'safe123',
    );

    expect(state.notificationEnabled('mood_reminder'), isTrue);
    expect(state.notificationEnabled('audio_reminder'), isFalse);
    await state.setNotification('audio_reminder', true);
    await state.setNotification('mood_reminder', false);

    final restored = AppState.preview(store: store);
    await restored.initialize();

    expect(restored.notificationEnabled('audio_reminder'), isTrue);
    expect(restored.notificationEnabled('mood_reminder'), isFalse);
    expect(restored.notificationEnabled('weekly_report'), isTrue);
  });

  test(
    'deleting an account removes credentials and requires signing in again',
    () async {
      final credentials = MemoryCredentialStore();
      final state = AppState.preview(credentials: credentials);
      await state.register(
        name: 'Amina Rahman',
        email: 'amina@example.com',
        password: 'safe123',
      );
      await state.setNotification('weekly_report', false);

      await state.deleteAccount();

      expect(state.isAuthenticated, isFalse);
      expect(state.email, isNull);
      expect(credentials.values.containsKey('amina@example.com'), isFalse);
      expect(state.notificationEnabled('weekly_report'), isTrue);
      expect(
        await state.login(email: 'amina@example.com', password: 'safe123'),
        'invalid',
      );
    },
  );

  testWidgets('profile tab shows the account and honest integration states', (
    tester,
  ) async {
    final state = await signedInState();
    await tester.pumpWidget(MonerBondhuApp(state: state));

    await tester.tap(find.byKey(const Key('tab-profile')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('profile-name')), findsOneWidget);
    expect(find.text('Amina Rahman'), findsWidgets);
    expect(find.text('amina@example.com'), findsOneWidget);
    expect(find.text('Payments are not configured yet'), findsOneWidget);
    expect(find.text('Device account'), findsOneWidget);
    expect(find.byKey(const Key('sign-out')), findsOneWidget);
  });

  testWidgets('sign out returns to the authentication screen', (tester) async {
    final state = await signedInState();
    await tester.pumpWidget(MonerBondhuApp(state: state));

    await tester.tap(find.byKey(const Key('tab-profile')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('sign-out')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('sign-out')));
    await tester.pumpAndSettle();

    expect(find.text('Create your safe space'), findsOneWidget);
    expect(find.byKey(const Key('auth-submit')), findsOneWidget);
  });

  testWidgets('guest profile explains the limitation and offers an account', (
    tester,
  ) async {
    final state = AppState.preview();
    await state.setLanguage('en', markSelected: true);
    await state.completeOnboarding();
    await state.continueAsGuest();
    await tester.pumpWidget(MonerBondhuApp(state: state));

    await tester.tap(find.byKey(const Key('tab-profile')));
    await tester.pumpAndSettle();

    expect(find.text('Guest mode'), findsOneWidget);
    expect(find.byKey(const Key('guest-create-account')), findsOneWidget);
    expect(find.byKey(const Key('delete-account-tile')), findsNothing);
  });
}
