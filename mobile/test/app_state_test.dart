import 'package:flutter_test/flutter_test.dart';
import 'package:monerbondhu_wellness/data/app_state.dart';
import 'package:monerbondhu_wellness/data/local_store.dart';

class _FailingStore implements LocalStore {
  @override
  String? getString(String key) => null;

  @override
  Future<void> setString(String key, String value) async {
    throw StateError('storage unavailable');
  }

  @override
  Future<void> remove(String key) async {
    throw StateError('storage unavailable');
  }

  @override
  Future<void> clear() async {
    throw StateError('storage unavailable');
  }
}

void main() {
  test('device account persists and accepts the correct password', () async {
    final store = MemoryStore();
    final credentials = MemoryCredentialStore();
    final state = AppState.preview(store: store, credentials: credentials);
    await state.setLanguage('en', markSelected: true);
    await state.completeOnboarding();

    final registration = await state.register(
      name: 'Amina Rahman',
      email: 'Amina@Example.com',
      password: 'safe123',
    );

    expect(registration, isNull);
    expect(state.email, 'amina@example.com');
    expect(credentials.values['amina@example.com'], isNotNull);
    expect(credentials.values['amina@example.com'], isNot(contains('safe123')));

    await state.logout();
    expect(state.isAuthenticated, isFalse);
    expect(
      await state.login(email: 'amina@example.com', password: 'wrong'),
      'invalid',
    );
    expect(
      await state.login(email: 'amina@example.com', password: 'safe123'),
      isNull,
    );
    expect(state.displayName, 'Amina Rahman');

    final restored = AppState.preview(store: store, credentials: credentials);
    await restored.initialize();
    expect(restored.isAuthenticated, isTrue);
    expect(restored.languageSelected, isTrue);
    expect(restored.onboardingComplete, isTrue);
    expect(restored.email, 'amina@example.com');
  });

  test('guest storage failure is reported and clears the busy state', () async {
    final state = AppState.preview(store: _FailingStore());

    final result = await state.continueAsGuest();

    expect(result, 'storage');
    expect(state.busy, isFalse);
    expect(state.isAuthenticated, isFalse);
  });

  test('duplicate device accounts are rejected', () async {
    final state = AppState.preview();
    await state.register(
      name: 'Amina',
      email: 'amina@example.com',
      password: 'safe123',
    );
    await state.logout();

    final result = await state.register(
      name: 'Another User',
      email: 'amina@example.com',
      password: 'different',
    );

    expect(result, 'exists');
    expect(state.isAuthenticated, isFalse);
  });
}
