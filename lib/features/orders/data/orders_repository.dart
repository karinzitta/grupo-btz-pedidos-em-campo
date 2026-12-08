import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:field_orders/core/database/app_database.dart';
import 'package:field_orders/core/database/database_provider.dart';
import 'package:field_orders/core/database/enums.dart';
import 'package:field_orders/core/network/api_client.dart';
import 'package:field_orders/core/network/api_client_provider.dart';
import 'package:field_orders/core/network/api_response.dart';
import 'package:field_orders/core/network/api_routes.dart';
import 'package:field_orders/features/orders/data/order_mappers.dart';
import 'package:field_orders/features/orders/data/orders_store.dart';
import 'package:field_orders/features/orders/domain/order_draft.dart';
import 'package:field_orders/features/orders/domain/order_summary.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:uuid/uuid.dart';

part 'orders_repository.g.dart';

/// Reads and writes orders on the device, and pulls them from the server. What
/// goes back to the server is `OrderSyncQueue`'s job.
class OrdersRepository {
  OrdersRepository({
    required this._api,
    required this._db,
    required this._store,
    this._now = DateTime.now,
  });

  static const pageSize = 20;

  final ApiClient _api;
  final AppDatabase _db;
  final OrdersStore _store;
  final DateTime Function() _now;

  /// [search] matches the customer name. It only sees orders already on the
  /// device, and SQLite folds the case of ASCII letters only.
  Stream<List<OrderSummary>> watchOrders({
    OrderStatus? status,
    String search = '',
  }) {
    final query = _db.select(_db.orders)
      ..orderBy([(o) => OrderingTerm.desc(o.createdAt)]);
    if (status != null) query.where((o) => o.status.equalsValue(status));
    final term = search.trim();
    if (term.isNotEmpty) {
      final escaped = term.replaceAllMapped(
        RegExp(r'[\\%_]'),
        (match) => '\\${match[0]}',
      );
      query.where((o) => o.customerName.like('%$escaped%', escapeChar: r'\'));
    }
    return query.watch().map(
      (rows) => [for (final row in rows) row.toSummary()],
    );
  }

  /// Orders with changes the server has not accepted yet. A conflicted order is
  /// not counted: it is waiting for the user, not for the network.
  Stream<int> watchPendingCount() {
    final count = _db.orders.localId.count();
    return (_db.selectOnly(_db.orders)
          ..addColumns([count])
          ..where(_db.orders.syncStatus.equalsValue(SyncStatus.pending)))
        .map((row) => row.read(count)!)
        .watchSingle();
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
      await _store.writeServer(json, localId: existing?.localId ?? serverUuid);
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
        order: rows.first.readTable(_db.orders).toSummary(),
        items: [
          for (final row in rows)
            ?row.readTableOrNull(_db.orderItems)?.toLine(),
        ],
      );
    });
  }

  /// Opening an order refreshes it, which also brings the current `version`
  /// that an edit needs. Local changes the server has not seen are kept.
  Future<void> fetchDetail(String localId) async {
    final serverUuid = (await _store.order(localId))?.serverUuid;
    if (serverUuid == null) return;
    final response = await _api.get('$ordersPath/$serverUuid');
    await _db.transaction(() async {
      final current = await _store.order(localId);
      if (current?.syncStatus != SyncStatus.synced) return;
      await _store.writeServer(response.object, localId: localId);
    });
  }

  /// Saves the order and queues its creation in one transaction, so a crash
  /// cannot leave one without the other.
  Future<String> createOrder(OrderDraft draft) async {
    final localId = const Uuid().v4();
    final now = _now();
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
      await _replaceDraftItems(localId, draft);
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
        final order = await _store.order(localId);
        if (order == null || order.status != OrderStatus.draft) {
          throw StateError('Only a draft order can be edited');
        }
        await _store.updateOrder(
          localId,
          OrdersCompanion(
            customerUuid: Value(draft.customerUuid),
            customerName: Value(draft.customerName),
            notes: Value(draft.notes),
            total: Value(draft.total),
            syncStatus: const Value(SyncStatus.pending),
            updatedAt: Value(_now()),
          ),
        );
        await _replaceDraftItems(localId, draft);

        // An edit before the first sync, or a second edit, only changes what
        // the queued request will send. A create that may already be on the
        // server keeps its payload, which is what the duplicate check matches
        // against, and the edit goes out as an update behind it.
        final queued =
            await (_db.select(_db.syncQueue)
                  ..where(
                    (q) =>
                        q.orderLocalId.equals(localId) &
                        q.operation.isInValues([
                          SyncOperation.create,
                          SyncOperation.update,
                        ]),
                  )
                  ..orderBy([(q) => OrderingTerm.desc(q.id)])
                  ..limit(1))
                .getSingleOrNull();
        final payload = jsonEncode(draft.toPayload());
        final maybeSent =
            queued?.operation == SyncOperation.create &&
            queued?.sendingSince != null;
        if (queued != null && !maybeSent) {
          await _store.updateQueued(
            queued.id,
            SyncQueueCompanion(
              payload: Value(payload),
              // The edit may be the fix for a rejected request.
              lastError: const Value(null),
              attempts: const Value(0),
              nextAttemptAt: const Value(null),
            ),
          );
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
        final order = await _store.order(localId);
        final allowed = switch (order?.status) {
          OrderStatus.draft => next == OrderStatus.sent,
          OrderStatus.sent => next == OrderStatus.invoiced,
          _ => false,
        };
        if (order == null || !allowed) {
          throw StateError('Cannot move an order to ${next.name}');
        }
        await _store.updateOrder(
          localId,
          OrdersCompanion(
            status: Value(next),
            syncStatus: const Value(SyncStatus.pending),
            updatedAt: Value(_now()),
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

  Future<void> _replaceDraftItems(String localId, OrderDraft draft) =>
      _store.replaceItems(localId, [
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
      ]);
}

@riverpod
Stream<OrderDetail?> orderDetail(Ref ref, String localId) =>
    ref.watch(ordersRepositoryProvider).watchOrder(localId);

@riverpod
Stream<int> pendingOrders(Ref ref) =>
    ref.watch(ordersRepositoryProvider).watchPendingCount();

@Riverpod(keepAlive: true)
OrdersRepository ordersRepository(Ref ref) => OrdersRepository(
  api: ref.watch(apiClientProvider),
  db: ref.watch(appDatabaseProvider),
  store: ref.watch(ordersStoreProvider),
);
