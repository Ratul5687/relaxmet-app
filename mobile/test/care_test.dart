import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monerbondhu_wellness/app.dart';
import 'package:monerbondhu_wellness/data/app_state.dart';
import 'package:monerbondhu_wellness/data/local_store.dart';
import 'package:monerbondhu_wellness/data/pharmacy_controller.dart';

import 'support/medicines.dart';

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
  test('cart persists, prunes unpublished medicines, and saves an order', () async {
    final store = MemoryStore();
    final controller = PharmacyController.preview(
      store: store,
      medicines: testMedicines(),
      clock: () => DateTime(2026, 12, 19, 10, 30),
    );

    await controller.increment('paracetamol_500');
    await controller.increment('paracetamol_500');
    await controller.increment('ors_sachet');
    expect(controller.totalItems, 3);
    expect(controller.quantityOf('paracetamol_500'), 2);
    expect(controller.subtotalCents, 2500 * 2 + 600);

    await controller.decrement('paracetamol_500');
    expect(controller.quantityOf('paracetamol_500'), 1);

    await controller.increment('unknown_medicine');
    expect(controller.totalItems, 2);

    final restored = PharmacyController.preview(store: store);
    await restored.initialize();
    expect(restored.totalItems, 2);

    restored.setMedicines(testMedicines());
    expect(restored.lines, hasLength(2));

    final order = await restored.placeOrder();
    expect(order, isNotNull);
    expect(order!.itemCount, 2);
    expect(order.totalCents, 2500 + 600);
    expect(restored.cartEmpty, isTrue);

    final afterRestart = PharmacyController.preview(store: store);
    await afterRestart.initialize();
    expect(afterRestart.cartEmpty, isTrue);
    expect(afterRestart.orders.length, 1);
    expect(afterRestart.orders.first.lines.length, 2);

    await afterRestart.clearOrders();
    expect(afterRestart.orders, isEmpty);
    expect(store.getString(PharmacyController.ordersKey), isNull);
  });

  test('cart drops medicines that are no longer published', () async {
    final controller = PharmacyController.preview(medicines: testMedicines());

    await controller.increment('ors_sachet');
    expect(controller.totalItems, 1);

    controller.setMedicines([testMedicine('paracetamol_500')]);

    expect(controller.quantityOf('ors_sachet'), 0);
    expect(controller.cartEmpty, isTrue);
  });

  testWidgets('doctors screen stays empty and cannot book', (tester) async {
    tester.view.physicalSize = const Size(900, 2300);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = await signedInState();
    await tester.pumpWidget(RelaxMetApp(state: state));

    await tester.tap(find.byKey(const Key('home-doctors-tile')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('doctors-empty')), findsOneWidget);
    expect(find.text('No verified doctors yet'), findsOneWidget);
    final button = tester.widget<FilledButton>(
      find.byKey(const Key('doctors-book')),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('pharmacy shows live medicines, filters and saves an order', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2300);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = await signedInState();
    final pharmacy = PharmacyController.preview(medicines: testMedicines());
    await pharmacy.saveAddress(
      const PharmacyAddress(
        name: 'Test User',
        phone: '01712345678',
        line: 'Kumarkhali, Rajbari',
      ),
    );

    await tester.pumpWidget(RelaxMetApp(state: state, pharmacy: pharmacy));

    await tester.tap(find.byKey(const Key('home-pharmacy-tile')));
    await tester.pumpAndSettle();

    // The demo banner and demo catalogue are gone; live medicines are listed.
    expect(find.byKey(const Key('pharmacy-demo-banner')), findsNothing);
    expect(
      find.byKey(const Key('pharmacy-card-paracetamol_500')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('pharmacy-card-ors_sachet')), findsOneWidget);

    // Search lives on the All Medicines screen.
    await tester.tap(find.byKey(const Key('pharmacy-search-launcher')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('pharmacy-search')), 'ORS');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pharmacy-card-ors_sachet')), findsOneWidget);
    expect(
      find.byKey(const Key('pharmacy-card-paracetamol_500')),
      findsNothing,
    );
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('pharmacy-add-paracetamol_500')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('pharmacy-qty-paracetamol_500')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('pharmacy-plus-paracetamol_500')));
    await tester.pumpAndSettle();
    expect(pharmacy.totalItems, 2);
    expect(find.byKey(const Key('pharmacy-cart-count')), findsOneWidget);

    await tester.tap(find.byKey(const Key('pharmacy-open-cart')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pharmacy-order-summary')), findsOneWidget);

    await tester.tap(find.byKey(const Key('pharmacy-checkout-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pharmacy-checkout-page')), findsOneWidget);

    await tester.tap(find.byKey(const Key('pharmacy-place-order')));
    await tester.pumpAndSettle();
    expect(find.text('Confirm order?'), findsOneWidget);

    await tester.tap(find.byKey(const Key('pharmacy-confirm-order')));
    await tester.pumpAndSettle();

    expect(pharmacy.orders.length, 1);
    expect(pharmacy.cartEmpty, isTrue);
    expect(pharmacy.orders.first.id.startsWith('RM'), isTrue);
    expect(find.byKey(const Key('pharmacy-tracking-page')), findsOneWidget);
    expect(find.byKey(const Key('pharmacy-order-code')), findsOneWidget);
  });

  testWidgets('premium screen keeps payment disabled', (tester) async {
    tester.view.physicalSize = const Size(900, 2300);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = await signedInState();
    await tester.pumpWidget(RelaxMetApp(state: state));

    await tester.tap(find.byKey(const Key('tab-profile')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-premium-tile')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('premium-plans')), findsOneWidget);
    final subscribe = tester.widget<FilledButton>(
      find.byKey(const Key('premium-subscribe')),
    );
    expect(subscribe.onPressed, isNull);
  });
}
