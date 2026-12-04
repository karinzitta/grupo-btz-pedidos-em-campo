import 'package:drift/drift.dart';
import 'package:field_orders/core/money.dart';

import 'enums.dart';
import 'money_converter.dart';
import 'tables/customers.dart';
import 'tables/order_items.dart';
import 'tables/orders.dart';
import 'tables/products.dart';
import 'tables/sync_queue.dart';

part 'app_database.g.dart';

@DriftDatabase(tables: [Orders, OrderItems, Customers, Products, SyncQueue])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    // SQLite ignores foreign keys unless they are enabled on every connection.
    beforeOpen: (details) => customStatement('PRAGMA foreign_keys = ON'),
  );
}
