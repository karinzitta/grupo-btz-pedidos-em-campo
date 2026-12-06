import 'package:field_orders/core/money.dart';
import 'package:field_orders/l10n/l10n.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/localized_app.dart';

void main() {
  Future<BuildContext> contextFor(WidgetTester tester, Locale locale) async {
    late BuildContext captured;
    await tester.pumpWidget(
      localizedApp(
        locale: locale,
        home: Builder(
          builder: (context) {
            captured = context;
            return const SizedBox();
          },
        ),
      ),
    );
    return captured;
  }

  testWidgets('English writes amounts with a point', (tester) async {
    final context = await contextFor(tester, const Locale('en'));

    expect(context.money(const Money.fromCents(128450)), 'R\$ 1,284.50');
  });

  testWidgets('Portuguese writes amounts with a comma', (tester) async {
    final context = await contextFor(tester, const Locale('pt'));

    expect(context.money(const Money.fromCents(128450)), 'R\$ 1.284,50');
    expect(context.money(const Money.fromCents(5)), 'R\$ 0,05');
  });

  testWidgets('dates and times follow the language', (tester) async {
    final day = DateTime(2026, 12, 4, 15, 30);

    final english = await contextFor(tester, const Locale('en'));
    expect(english.date(day), 'Dec 4, 2026');
    expect(english.time(day), '15:30');

    final portuguese = await contextFor(tester, const Locale('pt'));
    expect(portuguese.date(day), '4 de dez. de 2026');
  });
}
