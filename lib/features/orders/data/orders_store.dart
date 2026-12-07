import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:field_orders/core/database/app_database.dart';
import 'package:field_orders/core/database/database_provider.dart';
import 'package:field_orders/core/database/enums.dart';
import 'package:field_orders/core/money.dart';
import 'package:field_orders/core/network/api_response.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'orders_store.g.dart';

/// The writes on orders that the repository, the sync queue and the conflict
/// resolver all need.
class OrdersStore {
  OrdersStore(this._db);

  final AppDatabase _db;

  /// Writes the server's version of an order. The items are replaced only when
  /// the response carries them: the list endpoint does not.
  Future<void> writeServer(Json json, {required String localId}) async {
    final customer = json['customer']! as Json;
    await _db
        .into(_db.orders)
        .insertOnConflictUpdate(
          OrdersCompanion.insert(
            localId: localId,
            serverUuid: Value(json['uuid']! as String),
            customerUuid: customer['uuid']! as String,
            customerName: customer['name']! as String,
            notes: Value(json['notes'] as String?),
            status: OrderStatus.values.byName(json['status']! as String),
            total: Money.parse(json['total']! as String),
            version: Value(json['version']! as int),
            syncStatus: SyncStatus.synced,
            // Whatever was kept about a conflict is stale once the server's
            // version is what the order holds.
            serverSnapshot: const Value(null),
            lastSyncError: const Value(null),
            createdAt: DateTime.parse(json['created_at']! as String),
            updatedAt: DateTime.parse(json['updated_at']! as String),
          ),
        );
    if (json['items'] case final List<Object?> items) {
      await replaceItems(localId, [
        for (final (index, item) in items.cast<Json>().indexed)
          OrderItemsCompanion.insert(
            orderLocalId: localId,
            productUuid: item['product_uuid']! as String,
            productName: item['product_name']! as String,
            quantity: item['quantity']! as int,
            unitPrice: Money.parse(item['unit_price']! as String),
            total: Money.parse(item['total']! as String),
            position: item['position'] as int? ?? index + 1,
          ),
      ]);
    }
  }

  Future<void> replaceItems(
    String localId,
    List<OrderItemsCompanion> items,
  ) async {
    await _db.orderItems.deleteWhere((i) => i.orderLocalId.equals(localId));
    await _db.batch((batch) => batch.insertAll(_db.orderItems, items));
  }

  Future<Order?> order(String localId) => (_db.select(
    _db.orders,
  )..where((o) => o.localId.equals(localId))).getSingleOrNull();

  Future<void> updateOrder(String localId, OrdersCompanion values) =>
      (_db.update(
        _db.orders,
      )..where((o) => o.localId.equals(localId))).write(values);

  Future<void> updateQueued(int id, SyncQueueCompanion values) =>
      (_db.update(_db.syncQueue)..where((q) => q.id.equals(id))).write(values);

  Future<void> deleteQueued(int id) =>
      (_db.delete(_db.syncQueue)..where((q) => q.id.equals(id))).go();

  Future<void> storeServerCopy(String localId, Json server) => updateOrder(
    localId,
    OrdersCompanion(serverSnapshot: Value(jsonEncode(server))),
  );
}

@Riverpod(keepAlive: true)
OrdersStore ordersStore(Ref ref) => OrdersStore(ref.watch(appDatabaseProvider));
