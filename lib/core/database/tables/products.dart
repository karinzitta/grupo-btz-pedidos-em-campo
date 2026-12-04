import 'package:drift/drift.dart';

import '../money_converter.dart';

class Products extends Table {
  TextColumn get uuid => text()();
  TextColumn get sku => text()();
  TextColumn get name => text()();
  TextColumn get unit => text()();
  IntColumn get price =>
      integer().named('price_cents').map(const MoneyConverter())();
  BoolColumn get active => boolean()();

  @override
  Set<Column<Object>> get primaryKey => {uuid};
}
