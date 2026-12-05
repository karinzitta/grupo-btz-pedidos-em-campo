import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:field_orders/core/database/app_database.dart';
import 'package:field_orders/core/database/database_provider.dart';
import 'package:field_orders/core/database/enums.dart';
import 'package:field_orders/core/money.dart';
import 'package:field_orders/core/network/api_client.dart';
import 'package:field_orders/core/network/api_exception.dart';
import 'package:field_orders/core/network/api_client_provider.dart';
import 'package:field_orders/core/network/api_response.dart';
import 'package:field_orders/core/network/api_routes.dart';
import 'package:field_orders/features/orders/domain/order_draft.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:uuid/uuid.dart';

part 'orders_repository.g.dart';

class OrderDetail {
  const OrderDetail({required this.order, required this.items});

  final Order order;
  final List<OrderItem> items;
}

class OrdersRepository {
  OrdersRepository({required this._api, required this._db});

  static const pageSize = 20;

  final ApiClient _api;
  final AppDatabase _db;
  var _syncing = false;

  Stream<List<Order>> watchOrders({OrderStatus? status}) {
    final query = _db.select(_db.orders)
      ..orderBy([(o) => OrderingTerm.desc(o.createdAt)]);
    if (status != null) query.where((o) => o.status.equalsValue(status));
    return query.watch();
  }

  /// Saves one page from the server and returns whether there is a next one.
  Future<bool> fetchPage(int page, {OrderStatus? status}) async {
    final response = await _api.get(
      ordersPath,
      query: {
        'page': page,
        'per_page': pageSize,
        if (status != null) 'status': status.name,
      },
    );
    await _db.transaction(() => _save(response.list));
    return response.meta?.hasNextPage ?? false;
  }

  Future<void> _save(List<Json> rows) async {
    final known =
        await (_db.select(_db.orders)..where(
              (o) => o.serverUuid.isIn([
                for (final row in rows) row['uuid']! as String,
              ]),
            ))
            .get();
    final byServerUuid = {for (final order in known) order.serverUuid: order};

    for (final json in rows) {
      final serverUuid = json['uuid']! as String;
      final existing = byServerUuid[serverUuid];
      // A pending or conflicting order holds local edits the server has not seen.
      if (existing != null && existing.syncStatus != SyncStatus.synced) {
        continue;
      }
      await _writeServer(json, localId: existing?.localId ?? serverUuid);
    }
  }

  /// Writes the server's version of an order. The items are replaced only when
  /// the response carries them: the list endpoint does not.
  Future<void> _writeServer(Json json, {required String localId}) async {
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
            createdAt: DateTime.parse(json['created_at']! as String),
            updatedAt: DateTime.parse(json['updated_at']! as String),
          ),
        );
    if (json['items'] case final List<Object?> items) {
      await _db.orderItems.deleteWhere((i) => i.orderLocalId.equals(localId));
      await _db.batch(
        (batch) => batch.insertAll(_db.orderItems, [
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
        ]),
      );
    }
  }

  Stream<OrderDetail?> watchOrder(String localId) {
    final query =
        _db.select(_db.orders).join([
            leftOuterJoin(
              _db.orderItems,
              _db.orderItems.orderLocalId.equalsExp(_db.orders.localId),
            ),
          ])
          ..where(_db.orders.localId.equals(localId))
          ..orderBy([OrderingTerm.asc(_db.orderItems.position)]);
    return query.watch().map((rows) {
      if (rows.isEmpty) return null;
      return OrderDetail(
        order: rows.first.readTable(_db.orders),
        items: [for (final row in rows) ?row.readTableOrNull(_db.orderItems)],
      );
    });
  }

  /// Opening an order refreshes it, which also brings the current `version`
  /// that an edit needs. Local changes the server has not seen are kept.
  Future<void> fetchDetail(String localId) async {
    final serverUuid = (await _order(localId))?.serverUuid;
    if (serverUuid == null) return;
    final response = await _api.get('$ordersPath/$serverUuid');
    await _db.transaction(() async {
      final current = await _order(localId);
      if (current?.syncStatus != SyncStatus.synced) return;
      await _writeServer(response.object, localId: localId);
    });
  }

  /// Saves the order and queues its creation in one transaction, so a crash
  /// cannot leave one without the other.
  Future<String> createOrder(OrderDraft draft) async {
    final localId = const Uuid().v4();
    final now = DateTime.now();
    await _db.transaction(() async {
      await _db
          .into(_db.orders)
          .insert(
            OrdersCompanion.insert(
              localId: localId,
              customerUuid: draft.customerUuid,
              customerName: draft.customerName,
              notes: Value(draft.notes),
              status: OrderStatus.draft,
              total: draft.total,
              syncStatus: SyncStatus.pending,
              createdAt: now,
              updatedAt: now,
            ),
          );
      await _replaceItems(localId, draft);
      await _db
          .into(_db.syncQueue)
          .insert(
            SyncQueueCompanion.insert(
              orderLocalId: localId,
              operation: SyncOperation.create,
              payload: jsonEncode(draft.toPayload()),
            ),
          );
    });
    return localId;
  }

  Future<void> updateOrder(String localId, OrderDraft draft) =>
      _db.transaction(() async {
        final order = await _order(localId);
        if (order == null || order.status != OrderStatus.draft) {
          throw StateError('Only a draft order can be edited');
        }
        await (_db.update(
          _db.orders,
        )..where((o) => o.localId.equals(localId))).write(
          OrdersCompanion(
            customerUuid: Value(draft.customerUuid),
            customerName: Value(draft.customerName),
            notes: Value(draft.notes),
            total: Value(draft.total),
            syncStatus: const Value(SyncStatus.pending),
            updatedAt: Value(DateTime.now()),
          ),
        );
        await _replaceItems(localId, draft);

        // An edit before the first sync, or a second edit, only changes what
        // the queued request will send.
        final queued =
            await (_db.select(_db.syncQueue)..where(
                  (q) =>
                      q.orderLocalId.equals(localId) &
                      q.operation.isInValues([
                        SyncOperation.create,
                        SyncOperation.update,
                      ]),
                ))
                .getSingleOrNull();
        final payload = jsonEncode(draft.toPayload());
        if (queued != null) {
          await (_db.update(_db.syncQueue)
                ..where((q) => q.id.equals(queued.id)))
              .write(SyncQueueCompanion(payload: Value(payload)));
        } else {
          await _db
              .into(_db.syncQueue)
              .insert(
                SyncQueueCompanion.insert(
                  orderLocalId: localId,
                  operation: SyncOperation.update,
                  payload: payload,
                ),
              );
        }
      });

  /// Moves the order forward locally and queues the change. The version is not
  /// stored here: the request reads it when it goes out, after any queued
  /// create or update has given the order its current one.
  Future<void> changeStatus(String localId, OrderStatus next) =>
      _db.transaction(() async {
        final order = await _order(localId);
        final allowed = switch (order?.status) {
          OrderStatus.draft => next == OrderStatus.sent,
          OrderStatus.sent => next == OrderStatus.invoiced,
          _ => false,
        };
        if (order == null || !allowed) {
          throw StateError('Cannot move an order to ${next.name}');
        }
        await (_db.update(
          _db.orders,
        )..where((o) => o.localId.equals(localId))).write(
          OrdersCompanion(
            status: Value(next),
            syncStatus: const Value(SyncStatus.pending),
            updatedAt: Value(DateTime.now()),
          ),
        );
        await _db
            .into(_db.syncQueue)
            .insert(
              SyncQueueCompanion.insert(
                orderLocalId: localId,
                operation: SyncOperation.status,
                payload: jsonEncode({'status': next.name}),
              ),
            );
      });

  Future<void> _replaceItems(String localId, OrderDraft draft) async {
    await _db.orderItems.deleteWhere((i) => i.orderLocalId.equals(localId));
    await _db.batch(
      (batch) => batch.insertAll(_db.orderItems, [
        for (final (index, item) in draft.items.indexed)
          OrderItemsCompanion.insert(
            orderLocalId: localId,
            productUuid: item.productUuid,
            productName: item.productName,
            quantity: item.quantity,
            unitPrice: item.unitPrice,
            total: item.total,
            position: index + 1,
          ),
      ]),
    );
  }

  Future<Order?> _order(String localId) => (_db.select(
    _db.orders,
  )..where((o) => o.localId.equals(localId))).getSingleOrNull();

  /// Sends the queue in order until the first failure that is not specific to
  /// one order. Orders that fail for their own reasons are skipped, so they do
  /// not hold back the others.
  Future<void> syncPending() async {
    if (_syncing) return;
    _syncing = true;
    try {
      final skipped = <String>{};
      while (true) {
        final next =
            await (_db.select(_db.syncQueue)
                  ..where((q) => q.orderLocalId.isNotIn(skipped))
                  ..orderBy([(q) => OrderingTerm.asc(q.id)])
                  ..limit(1))
                .getSingleOrNull();
        if (next == null) return;
        try {
          await _send(next);
        } on ValidationException catch (error) {
          await _rejected(next, error.message);
          skipped.add(next.orderLocalId);
        } on ConflictException {
          await _markConflict(next);
          skipped.add(next.orderLocalId);
        } on ForbiddenException {
          // Only an admin can invoice. The local change cannot be sent, so the
          // order needs the same way out as a conflict.
          await _markConflict(next);
          skipped.add(next.orderLocalId);
        } on NotFoundException {
          await _markConflict(next);
          skipped.add(next.orderLocalId);
        } on ApiException {
          // Offline, rate limited, server down or signed out: try again later.
          return;
        }
      }
    } finally {
      _syncing = false;
    }
  }

  Future<void> _send(QueuedOperation operation) async {
    final order = await _order(operation.orderLocalId);
    if (order == null) {
      await (_db.delete(
        _db.syncQueue,
      )..where((q) => q.id.equals(operation.id))).go();
      return;
    }
    final body = jsonDecode(operation.payload) as Json;
    final ApiResponse response;
    // Set before the request and kept on a network failure: the server may
    // have received it, and resending a create could duplicate the order.
    await (_db.update(_db.syncQueue)..where((q) => q.id.equals(operation.id)))
        .write(SyncQueueCompanion(sendingSince: Value(DateTime.now())));
    switch (operation.operation) {
      case SyncOperation.create:
        response = await _api.post(ordersPath, body: body);
      case SyncOperation.update:
        response = await _api.put(
          '$ordersPath/${order.serverUuid}',
          body: {...body, 'version': order.version},
        );
      case SyncOperation.status:
        response = await _api.patch(
          '$ordersPath/${order.serverUuid}/status',
          body: {...body, 'version': order.version},
        );
      case SyncOperation.delete:
        throw UnsupportedError('delete is not queued yet');
    }
    await _db.transaction(() async {
      await _writeServer(response.object, localId: order.localId);
      await (_db.delete(
        _db.syncQueue,
      )..where((q) => q.id.equals(operation.id))).go();
      await _keepLocalChanges(order.localId);
    });
  }

  /// The server's answer describes the order before the operations still in
  /// the queue, so what they will change is put back.
  Future<void> _keepLocalChanges(String localId) async {
    final remaining = await (_db.select(
      _db.syncQueue,
    )..where((q) => q.orderLocalId.equals(localId))).get();
    if (remaining.isEmpty) return;
    final lastStatus = remaining
        .where((q) => q.operation == SyncOperation.status)
        .map((q) => (jsonDecode(q.payload) as Json)['status']! as String)
        .lastOrNull;
    await (_db.update(
      _db.orders,
    )..where((o) => o.localId.equals(localId))).write(
      OrdersCompanion(
        syncStatus: const Value(SyncStatus.pending),
        status: lastStatus == null
            ? const Value.absent()
            : Value(OrderStatus.values.byName(lastStatus)),
      ),
    );
  }

  Future<void> _rejected(QueuedOperation operation, String message) =>
      (_db.update(
        _db.syncQueue,
      )..where((q) => q.id.equals(operation.id))).write(
        SyncQueueCompanion(
          lastError: Value(message),
          sendingSince: const Value(null),
        ),
      );

  Future<void> _markConflict(QueuedOperation operation) =>
      (_db.update(_db.orders)
            ..where((o) => o.localId.equals(operation.orderLocalId)))
          .write(const OrdersCompanion(syncStatus: Value(SyncStatus.conflict)));
}

@riverpod
Stream<OrderDetail?> orderDetail(Ref ref, String localId) =>
    ref.watch(ordersRepositoryProvider).watchOrder(localId);

@Riverpod(keepAlive: true)
OrdersRepository ordersRepository(Ref ref) => OrdersRepository(
  api: ref.watch(apiClientProvider),
  db: ref.watch(appDatabaseProvider),
);
