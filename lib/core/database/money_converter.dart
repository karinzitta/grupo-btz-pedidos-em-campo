import 'package:drift/drift.dart';
import 'package:field_orders/core/money.dart';

class MoneyConverter extends TypeConverter<Money, int> {
  const MoneyConverter();

  @override
  Money fromSql(int fromDb) => Money.fromCents(fromDb);

  @override
  int toSql(Money value) => value.cents;
}
