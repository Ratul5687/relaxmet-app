import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monerbondhu_wellness/app.dart';
import 'package:monerbondhu_wellness/data/app_state.dart';

void main() {
  testWidgets('diagnose bengali mood layout overflow', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = AppState.preview();
    await state.setLanguage('bn', markSelected: true);
    await state.completeOnboarding();
    await state.register(
      name: 'Amina Rahman',
      email: 'amina@example.com',
      password: 'safe123',
    );

    final errors = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = (details) => errors.add(details);

    await tester.pumpWidget(RelaxMetApp(state: state));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tab-mood')));
    await tester.pumpAndSettle();

    FlutterError.onError = previous;
    for (final details in errors) {
      // ignore: avoid_print
      print('OVERFLOW-DIAG >>> ${details.toString()}');
    }
    tester.takeException();
  });
}
