import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monerbondhu_wellness/app.dart';
import 'package:monerbondhu_wellness/core/theme.dart';
import 'package:monerbondhu_wellness/data/app_state.dart';
import 'package:monerbondhu_wellness/data/audio_catalog.dart';
import 'package:monerbondhu_wellness/data/audio_controller.dart';
import 'package:monerbondhu_wellness/data/local_store.dart';
import 'package:monerbondhu_wellness/data/mood_controller.dart';
import 'package:monerbondhu_wellness/data/pharmacy_controller.dart';
import 'package:monerbondhu_wellness/screens/doctors_screen.dart';
import 'package:monerbondhu_wellness/screens/edit_profile_screen.dart';
import 'package:provider/provider.dart';

import 'support/medicines.dart';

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

class _RemoveFailStore implements LocalStore {
  final _inner = MemoryStore();

  @override
  String? getString(String key) => _inner.getString(key);

  @override
  Future<void> setString(String key, String value) =>
      _inner.setString(key, value);

  @override
  Future<void> remove(String key) async {
    throw StateError('remove rejected');
  }

  @override
  Future<void> clear() async {
    throw StateError('clear rejected');
  }
}

Future<AppState> _signedIn({LocalStore? store, String language = 'en'}) async {
  final state = AppState.preview(store: store);
  await state.setLanguage(language, markSelected: true);
  await state.completeOnboarding();
  await state.register(
    name: 'Amina Rahman',
    email: 'amina@example.com',
    password: 'safe123',
  );
  return state;
}

void _sizePhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(900, 2200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  group('settings', () {
    test('notification preference persists and restores', () async {
      final store = MemoryStore();
      final state = AppState.preview(store: store);

      expect(state.notificationEnabled('audio_reminder'), isFalse);

      await state.setNotification('audio_reminder', true);

      expect(state.notificationEnabled('audio_reminder'), isTrue);
      expect(store.getString('notif_audio_reminder'), 'true');

      final reloaded = AppState.preview(store: store);
      await reloaded.initialize();
      expect(reloaded.notificationEnabled('audio_reminder'), isTrue);
    });

    test('unknown notification keys are ignored', () async {
      final state = AppState.preview(store: MemoryStore());

      await state.setNotification('unknown_key', true);

      expect(state.notificationEnabled('unknown_key'), isFalse);
    });

    testWidgets('settings screen switch updates the app state', (tester) async {
      _sizePhone(tester);
      final state = await _signedIn();
      await tester.pumpWidget(RelaxMetApp(state: state));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('tab-profile')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const Key('profile-settings-tile')),
        180,
        scrollable: find
            .descendant(
              of: find.byKey(const Key('profile-scroll-view')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.tap(find.byKey(const Key('profile-settings-tile')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('settings-screen')), findsOneWidget);
      await tester.tap(find.byKey(const Key('notif-audio_reminder')));
      await tester.pumpAndSettle();

      expect(state.notificationEnabled('audio_reminder'), isTrue);
      expect(tester.takeException(), isNull);
    });
  });

  group('edit profile', () {
    testWidgets('rejects a too short name and saves a valid one', (
      tester,
    ) async {
      _sizePhone(tester);
      final state = await _signedIn();
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(
            theme: AppTheme.light,
            home: const EditProfileScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('edit-profile-name')), 'A');
      await tester.ensureVisible(find.byKey(const Key('edit-profile-save')));
      await tester.tap(find.byKey(const Key('edit-profile-save')));
      await tester.pumpAndSettle();

      expect(find.text('Enter at least 2 characters.'), findsOneWidget);
      expect(state.displayName, 'Amina Rahman');

      await tester.enterText(
        find.byKey(const Key('edit-profile-name')),
        '  Nadia Islam  ',
      );
      await tester.tap(find.byKey(const Key('edit-profile-save')));
      await tester.pumpAndSettle();

      expect(state.displayName, 'Nadia Islam');
      expect(tester.takeException(), isNull);
    });
  });

  group('pharmacy cart', () {
    test('quantities never go negative and empty carts cannot order', () async {
      final controller = PharmacyController.preview(medicines: testMedicines());
      await controller.initialize();
      await controller.clearCart();

      await controller.decrement('paracetamol_500');
      expect(controller.totalItems, 0);
      expect(controller.cartEmpty, isTrue);

      await controller.increment('paracetamol_500');
      await controller.increment('paracetamol_500');
      expect(controller.totalItems, 2);

      await controller.decrement('paracetamol_500');
      expect(controller.totalItems, 1);

      await controller.decrement('paracetamol_500');
      expect(controller.totalItems, 0);
      expect(controller.cartEmpty, isTrue);
      expect(await controller.placeOrder(), isNull);
    });

    test('an order empties the cart and is stored locally', () async {
      final controller = PharmacyController.preview(medicines: testMedicines());
      await controller.initialize();
      await controller.clearOrders();
      await controller.clearCart();

      await controller.increment('ors_sachet');
      final order = await controller.placeOrder();

      expect(order, isNotNull);
      expect(order!.lines.single.quantity, 1);
      expect(controller.cartEmpty, isTrue);
      expect(controller.hasOrders, isTrue);

      await controller.clearOrders();
      expect(controller.hasOrders, isFalse);
    });

    test('unknown products and the 20 item cap are enforced', () async {
      final controller = PharmacyController.preview(medicines: testMedicines());

      await controller.increment('does_not_exist');
      expect(controller.totalItems, 0);

      for (var i = 0; i < 25; i++) {
        await controller.increment('ors_sachet');
      }
      expect(controller.quantityOf('ors_sachet'), 20);
      expect(controller.totalItems, 20);
    });

    testWidgets('add button updates the cart badge', (tester) async {
      _sizePhone(tester);
      final state = await _signedIn();
      final pharmacy = PharmacyController.preview(medicines: testMedicines());
      await pharmacy.initialize();
      await pharmacy.clearCart();
      await tester.pumpWidget(RelaxMetApp(state: state, pharmacy: pharmacy));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const Key('home-pharmacy-tile')),
        180,
        scrollable: find
            .descendant(
              of: find.byKey(const Key('home-scroll-view')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.tap(find.byKey(const Key('home-pharmacy-tile')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('pharmacy-screen')), findsOneWidget);
      await tester.ensureVisible(
        find.byKey(const Key('pharmacy-add-paracetamol_500')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('pharmacy-add-paracetamol_500')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('pharmacy-qty-paracetamol_500')),
        findsOneWidget,
      );
      expect(pharmacy.totalItems, 1);
      expect(tester.takeException(), isNull);
    });
  });

  group('language and onboarding', () {
    testWidgets('language screen continues to onboarding', (tester) async {
      _sizePhone(tester);
      final state = AppState.preview(store: MemoryStore());
      await tester.pumpWidget(RelaxMetApp(state: state));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('language-title')), findsOneWidget);
      await tester.tap(find.byKey(const Key('language-en')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('language-continue')));
      await tester.pumpAndSettle();

      expect(state.language, 'en');
      expect(find.byKey(const Key('onboarding-next')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('onboarding can be skipped into the account screen', (
      tester,
    ) async {
      _sizePhone(tester);
      final state = AppState.preview(store: MemoryStore());
      await state.setLanguage('en', markSelected: true);
      await tester.pumpWidget(RelaxMetApp(state: state));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Skip for now'));
      await tester.pumpAndSettle();

      expect(state.onboardingComplete, isTrue);
      expect(find.byKey(const Key('auth-name')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('switching language updates visible copy', (tester) async {
      _sizePhone(tester);
      final state = await _signedIn(language: 'bn');
      await tester.pumpWidget(RelaxMetApp(state: state));
      await tester.pumpAndSettle();

      expect(find.textContaining('মনের কথা'), findsWidgets);

      await state.setLanguage('en');
      await tester.pumpAndSettle();

      expect(find.textContaining('Want to talk'), findsWidgets);
      expect(find.textContaining('মনের কথা'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('accessibility', () {
    testWidgets('profile control is labelled and meets the 48px target', (
      tester,
    ) async {
      _sizePhone(tester);
      final handle = tester.ensureSemantics();
      final state = await _signedIn();
      await tester.pumpWidget(RelaxMetApp(state: state));
      await tester.pumpAndSettle();

      expect(find.bySemanticsLabel(RegExp('Open profile')), findsOneWidget);
      final size = tester.getSize(find.byKey(const Key('home-profile-button')));
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));

      handle.dispose();
    });

    testWidgets('audio controls expose tooltips', (tester) async {
      _sizePhone(tester);
      final state = await _signedIn();
      final audio = AudioController.preview();
      await audio.select(demoAudioCatalog.first);
      await tester.pumpWidget(RelaxMetApp(state: state, audio: audio));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('mini-player-toggle')), findsOneWidget);
      expect(find.byTooltip('Pause'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('search clear control exposes an accessible name', (
      tester,
    ) async {
      _sizePhone(tester);
      final state = await _signedIn();
      await tester.pumpWidget(RelaxMetApp(state: state));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('tab-audio')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'night');
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('audio-clear-search')), findsOneWidget);
      expect(find.byTooltip('Clear search'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('storage failure handling', () {
    test(
      'a failed mood write is reported but the session keeps the entry',
      () async {
        final controller = MoodController.preview(store: _FailingStore());

        await controller.saveMood(3, note: 'tired');

        expect(controller.entries.length, 1);
        expect(controller.persistenceFailed, isTrue);
      },
    );

    test(
      'account deletion still signs out when storage rejects cleanup',
      () async {
        final state = await _signedIn(store: _RemoveFailStore());
        expect(state.isAuthenticated, isTrue);

        await expectLater(state.deleteAccount(), completes);

        expect(state.isAuthenticated, isFalse);
        expect(state.isGuest, isFalse);
      },
    );

    test('a language switch survives a failed write', () async {
      final state = AppState.preview(store: _FailingStore());

      await expectLater(state.setLanguage('en', markSelected: true), completes);

      expect(state.language, 'en');
      expect(state.languageSelected, isTrue);
    });

    test('a notification toggle survives a failed write', () async {
      final state = AppState.preview(store: _FailingStore());

      await expectLater(
        state.setNotification('audio_reminder', true),
        completes,
      );

      expect(state.notificationEnabled('audio_reminder'), isTrue);
      expect(state.notificationEnabled('mood_reminder'), isTrue);
    });

    test('pharmacy cart clears and orders when erase is rejected', () async {
      final controller = PharmacyController.preview(
        store: _RemoveFailStore(),
        medicines: testMedicines(),
      );
      await controller.initialize();
      await controller.increment('ors_sachet');

      final order = await controller.placeOrder();

      expect(order, isNotNull);
      expect(controller.cartEmpty, isTrue);
      expect(controller.hasOrders, isTrue);
      await expectLater(controller.clearOrders(), completes);
      expect(controller.hasOrders, isFalse);
      await expectLater(controller.clearCart(), completes);
    });
  });

  group('saved hub', () {
    testWidgets('a favourite audio opens the player from saved', (
      tester,
    ) async {
      _sizePhone(tester);
      final state = await _signedIn();
      final audio = AudioController.preview();
      await audio.toggleFavorite(demoAudioCatalog.first);

      await tester.pumpWidget(RelaxMetApp(state: state, audio: audio));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('tab-saved')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('saved-audio-calm_breeze')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('audio-player-screen')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('premium and doctors honesty', () {
    testWidgets('premium shows plans but no purchase is possible', (
      tester,
    ) async {
      _sizePhone(tester);
      final state = await _signedIn();
      await tester.pumpWidget(RelaxMetApp(state: state));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('tab-profile')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const Key('profile-premium-tile')),
        180,
        scrollable: find
            .descendant(
              of: find.byKey(const Key('profile-scroll-view')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.tap(find.byKey(const Key('profile-premium-tile')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('premium-screen')), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byKey(const Key('premium-subscribe')),
        200,
      );
      expect(find.byKey(const Key('premium-plans')), findsOneWidget);
      expect(find.text('Monthly'), findsOneWidget);
      expect(find.text('Yearly'), findsOneWidget);
      expect(find.text('Price not set'), findsNWidgets(2));

      final subscribe = tester.widget<FilledButton>(
        find.byKey(const Key('premium-subscribe')),
      );
      expect(subscribe.onPressed, isNull);
      expect(find.text('Payment service is not connected'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('doctors screen states that no verified doctor exists', (
      tester,
    ) async {
      _sizePhone(tester);
      final state = await _signedIn();
      await tester.pumpWidget(RelaxMetApp(state: state));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const Key('home-doctors-tile')),
        180,
        scrollable: find
            .descendant(
              of: find.byKey(const Key('home-scroll-view')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.tap(find.byKey(const Key('home-doctors-tile')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('doctors-screen')), findsOneWidget);
      expect(find.byKey(const Key('doctors-empty')), findsOneWidget);
      expect(find.text('No verified doctors yet'), findsOneWidget);
      expect(
        find.textContaining('No invented names, photos, or fees'),
        findsOneWidget,
      );

      final book = tester.widget<FilledButton>(
        find.byKey(const Key('doctors-book')),
      );
      expect(book.onPressed, isNull);
      expect(find.text('Appointments coming soon'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('doctors empty state switches to Bengali copy', (tester) async {
      _sizePhone(tester);
      final state = await _signedIn(language: 'bn');
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(
            theme: AppTheme.light,
            home: const DoctorsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('এখনো কোনো যাচাইকৃত চিকিৎসক নেই'), findsOneWidget);
      expect(find.text('No verified doctors yet'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
