import 'package:field_orders/app.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('app boots under a ProviderScope', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: FieldOrdersApp()));

    expect(find.text('Field Orders'), findsOneWidget);
  });
}
