import 'package:field_orders/core/money.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Money.parse', () {
    test('reads the API decimal string into cents', () {
      expect(Money.parse('18.90').cents, 1890);
      expect(Money.parse('0.01').cents, 1);
      expect(Money.parse('99999999.99').cents, 9999999999);
    });

    test('accepts a missing or short fraction', () {
      expect(Money.parse('5').cents, 500);
      expect(Money.parse('5.5').cents, 550);
    });

    test('rejects anything that is not a plain decimal amount', () {
      for (final value in ['', 'abc', '-1.00', '1,50', '1.999', '.50', '1.']) {
        expect(() => Money.parse(value), throwsFormatException, reason: value);
      }
    });
  });

  group('Money arithmetic', () {
    test('sums without floating point drift', () {
      final total = Money.parse('0.10') + Money.parse('0.20');

      expect(total, Money.parse('0.30'));
      expect(total.toDecimalString(), '0.30');
    });

    test('multiplies a unit price by a quantity', () {
      expect(Money.parse('18.90').times(3).toDecimalString(), '56.70');
    });

    test('zero is the identity for sums', () {
      expect(Money.zero + Money.parse('4.35'), Money.parse('4.35'));
    });
  });

  test('toDecimalString pads the cents', () {
    expect(const Money.fromCents(5).toDecimalString(), '0.05');
    expect(const Money.fromCents(1000).toDecimalString(), '10.00');
  });
}
