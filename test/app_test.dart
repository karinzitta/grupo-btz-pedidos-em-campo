import 'package:field_orders/app.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('first launch without a key asks for the API key', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});

    await tester.pumpWidget(const ProviderScope(child: FieldOrdersApp()));
    await tester.pumpAndSettle();

    expect(find.text('Save key'), findsOneWidget);
  });
}
