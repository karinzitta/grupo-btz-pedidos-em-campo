import 'package:drift/drift.dart';

import '../enums.dart';
import 'orders.dart';

@DataClassName('QueuedOperation')
@TableIndex(name: 'sync_queue_order_local_id', columns: {#orderLocalId})
class SyncQueue extends Table {
  /// Ids only grow, so ordering by id is the FIFO order within an order.
  IntColumn get id => integer().autoIncrement()();
  TextColumn get orderLocalId =>
      text().references(Orders, #localId, onDelete: KeyAction.cascade)();
  TextColumn get operation => textEnum<SyncOperation>()();
  TextColumn get payload => text()();
  IntColumn get attempts => integer().withDefault(const Constant(0))();
  DateTimeColumn get nextAttemptAt => dateTime().nullable()();

  /// Set before a request goes out and cleared on a definitive answer. A row
  /// that still has it after a crash may already have reached the server.
  DateTimeColumn get sendingSince => dateTime().nullable()();
  TextColumn get lastError => text().nullable()();
}
