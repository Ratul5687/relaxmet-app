import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monerbondhu_wellness/app.dart';
import 'package:monerbondhu_wellness/data/app_state.dart';
import 'package:monerbondhu_wellness/data/local_store.dart';
import 'package:monerbondhu_wellness/data/pharmacy_controller.dart';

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
  test('demo cart updates, persists, and becomes a local order', () async {
    final store = MemoryStore();
    final controller = PharmacyController.preview(
      store: store,
      clock: () => DateTime(2026, 12, 19, 10, 30),
    );

    await controller.increment('paracetamol_500');
    await controller.increment('paracetamol_500');
    await controller.increment('ors_sachet');
    expect(controller.totalItems, 3);
    expect(controller.quantityOf('paracetamol_500'), 2);

    await controller.decrement('paracetamol_500');
    expect(controller.quantityOf('paracetamol_500'), 1);

    await controller.increment('unknown_medicine');
    expect(controller.totalItems, 2);

    final restored = PharmacyController.preview(store: store);
    await restored.initialize();
    expect(restored.totalItems, 2);

    final order = await restored.placeOrder();
    expect(order, isNotNull);
    expect(order!.itemCount, 2);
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

  testWidgets('doctors screen stays empty and cannot book', (tester) async {
    tester.view.physicalSize = const Size(900, 2300);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = await signedInState();
    await tester.pumpWidget(MonerBondhuApp(state: state));

    await tester.tap(find.byKey(const Key('home-doctors-tile')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('doctors-empty')), findsOneWidget);
    expect(find.text('No verified doctors yet'), findsOneWidget);
    final button = tester.widget<FilledButton>(
      find.byKey(const Key('doctors-book')),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('pharmacy demo order is saved locally', (tester) async {
    tester.view.physicalSize = const Size(900, 2300);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = await signedInState();
    final pharmacy = PharmacyController.preview();

    await tester.pumpWidget(MonerBondhuApp(state: state, pharmacy: pharmacy));

    await tester.tap(find.byKey(const Key('home-pharmacy-tile')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('pharmacy-demo-banner')), findsOneWidget);

    await tester.tap(find.byKey(const Key('pharmacy-add-paracetamol_500')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('pharmacy-plus-paracetamol_500')));
    await tester.pumpAndSettle();
    expect(pharmacy.totalItems, 2);
    expect(find.byKey(const Key('pharmacy-cart-count')), findsOneWidget);

    await tester.tap(find.byKey(const Key('pharmacy-place-order')));
    await tester.pumpAndSettle();
    expect(find.text('Save demo order'), findsOneWidget);

    await tester.tap(find.byKey(const Key('pharmacy-confirm-order')));
    await tester.pumpAndSettle();

    expect(pharmacy.orders.length, 1);
    expect(pharmacy.cartEmpty, isTrue);
    expect(find.byKey(const Key('pharmacy-cart-count')), findsNothing);
    expect(
      find.textContaining('nothing was sent to a pharmacy'),
      findsOneWidget,
    );
  });

  testWidgets('premium screen keeps payment disabled', (tester) async {
    tester.view.physicalSize = const Size(900, 2300);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = await signedInState();
    await tester.pumpWidget(MonerBondhuApp(state: state));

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
