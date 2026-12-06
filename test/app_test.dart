import 'dart:ui';

import 'package:field_orders/app.dart';
import 'package:field_orders/core/l10n/locale_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<void> launch(
    WidgetTester tester, {
    Map<String, Object> saved = const {},
  }) async {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues(saved);
    final preferences = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(preferences)],
        child: const FieldOrdersApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('first launch without a key asks for the API key', (
    tester,
  ) async {
    await launch(tester);

    expect(find.text('Save key'), findsOneWidget);
  });

  testWidgets('an English device gets the English app', (tester) async {
    tester.platformDispatcher.localesTestValue = const [Locale('en', 'US')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    await launch(tester);

    expect(find.text('Save key'), findsOneWidget);
  });

  testWidgets('any other device language falls back to Portuguese', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = const [Locale('es', 'ES')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    await launch(tester);

    expect(find.text('Salvar chave'), findsOneWidget);
  });

  testWidgets('the saved language wins over the device language', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = const [Locale('en', 'US')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    await launch(tester, saved: {'locale': 'pt'});

    expect(find.text('Salvar chave'), findsOneWidget);
  });
}
