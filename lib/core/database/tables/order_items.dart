import 'package:drift/drift.dart';

import '../money_converter.dart';
import 'orders.dart';

class OrderItems extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get orderLocalId =>
      text().references(Orders, #localId, onDelete: KeyAction.cascade)();
  TextColumn get productUuid => text()();
  TextColumn get productName => text()();
  IntColumn get quantity => integer()();
  IntColumn get unitPrice =>
      integer().named('unit_price_cents').map(const MoneyConverter())();
  IntColumn get total =>
      integer().named('total_cents').map(const MoneyConverter())();
  IntColumn get position => integer()();

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {orderLocalId, position},
  ];
}
