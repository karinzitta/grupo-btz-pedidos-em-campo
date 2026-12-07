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
import 'package:field_orders/core/sync/retry_delay.dart';
import 'package:field_orders/features/orders/domain/order_conflict.dart';
import 'package:field_orders/features/orders/domain/order_draft.dart';
import 'package:field_orders/features/orders/domain/order_snapshot.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:uuid/uuid.dart';

part 'orders_repository.g.dart';

class OrderDetail {
  const OrderDetail({required this.order, required this.items});

  final Order order;
  final List<OrderItem> items;
}

class OrdersRepository {
  OrdersRepository({
    required this._api,
    required this._db,
    this._now = DateTime.now,
  });

  static const pageSize = 20;

  /// How far the device clock may be ahead of the server's, when deciding
  /// whether an order on the server is older than the one being sent.
  static const _clockSkew = Duration(minutes: 10);

  final ApiClient _api;
  final AppDatabase _db;
  final DateTime Function() _now;

  /// [search] matches the customer name. It only sees orders already on the
  /// device, and SQLite folds the case of ASCII letters only.
  Stream<List<Order>> watchOrders({OrderStatus? status, String search = ''}) {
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
    return query.watch();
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
            // Whatever was kept about a conflict is stale once the server's
            // version is what the order holds.
            serverSnapshot: const Value(null),
            lastSyncError: const Value(null),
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
          await (_db.update(
            _db.syncQueue,
          )..where((q) => q.id.equals(queued.id))).write(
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

  /// Sends what is due, oldest first, until something fails for a reason that
  /// affects every order (offline, rate limit, server down, signed out). A
  /// failure that belongs to one order only holds back that order. Running it
  /// one at a time is the caller's job: see `SyncEngine`.
  Future<void> syncPending() async {
    while (true) {
      final next = (await _queueHeads()).due(_now()).firstOrNull;
      if (next == null) return;
      try {
        await _send(next);
      } on ValidationException catch (error) {
        await _rejected(next, error.message);
      } on ConflictException {
        await _markConflict(next);
        await _keepServerCopy(next);
      } on ForbiddenException {
        // Only an admin can invoice. The local change cannot be sent, so the
        // order needs the same way out as a conflict.
        await _markConflict(next);
        await _keepServerCopy(next);
      } on NotFoundException {
        await _markConflict(next);
      } on ApiException catch (error) {
        // The queue stays as it is: the auth state decides when it resumes.
        if (error is! SessionExpiredException &&
            error is! InvalidApiKeyException) {
          await _retryLater(next, error);
        }
        return;
      }
    }
  }

  /// The oldest operation of each order that can go out. Later operations of
  /// the same order never jump ahead of it, and an order in conflict or with a
  /// rejected operation waits for the user.
  Future<List<QueuedOperation>> _queueHeads() async {
    final queue = await (_db.select(
      _db.syncQueue,
    )..orderBy([(q) => OrderingTerm.asc(q.id)])).get();
    final conflicted =
        (await (_db.select(_db.orders)
                  ..where((o) => o.syncStatus.equalsValue(SyncStatus.conflict)))
                .get())
            .map((o) => o.localId)
            .toSet();
    final seen = <String>{};
    return [
      for (final operation in queue)
        if (seen.add(operation.orderLocalId) &&
            operation.lastError == null &&
            !conflicted.contains(operation.orderLocalId))
          operation,
    ];
  }

  /// When the queue next has something to try, if it is only waiting on a
  /// backoff.
  Future<DateTime?> nextRetryAt() async {
    final now = _now();
    final waits = [
      for (final operation in await _queueHeads())
        if (operation.nextAttemptAt case final at? when at.isAfter(now)) at,
    ];
    if (waits.isEmpty) return null;
    return waits.reduce((a, b) => a.isBefore(b) ? a : b);
  }

  /// Back online: the waits were caused by the connection, not by the server,
  /// so they no longer apply.
  Future<void> clearBackoff() => _db
      .update(_db.syncQueue)
      .write(const SyncQueueCompanion(nextAttemptAt: Value(null)));

  Future<void> _retryLater(
    QueuedOperation operation,
    ApiException error,
  ) async {
    final attempts = operation.attempts + 1;
    final wait = switch (error) {
      RateLimitedException(:final retryAfter?) => retryAfter,
      _ => retryDelay(attempts),
    };
    await (_db.update(
      _db.syncQueue,
    )..where((q) => q.id.equals(operation.id))).write(
      SyncQueueCompanion(
        attempts: Value(attempts),
        nextAttemptAt: Value(_now().add(wait)),
      ),
    );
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
    // A create that was sent before and never answered may have made it to the
    // server, and the API has no idempotency key. Look for it first; if the
    // lookup fails nothing is sent, so the next try starts from the same doubt.
    final found =
        operation.operation == SyncOperation.create &&
            operation.sendingSince != null
        ? await _findSentCreate(order, body)
        : null;
    final ApiResponse response;
    if (found != null) {
      response = ApiResponse(statusCode: 200, data: found);
    } else {
      // Set before the request and kept on a network failure: the server may
      // have received it, and resending a create could duplicate the order.
      await (_db.update(_db.syncQueue)..where((q) => q.id.equals(operation.id)))
          .write(SyncQueueCompanion(sendingSince: Value(_now())));
      try {
        response = await _request(operation.operation, order, body);
      } on RateLimitedException {
        // A 429 means the request was refused, so there is nothing to wonder
        // about.
        await (_db.update(_db.syncQueue)
              ..where((q) => q.id.equals(operation.id)))
            .write(const SyncQueueCompanion(sendingSince: Value(null)));
        rethrow;
      }
    }
    await _db.transaction(() async {
      await _writeServer(response.object, localId: order.localId);
      await (_db.delete(
        _db.syncQueue,
      )..where((q) => q.id.equals(operation.id))).go();
      await _keepLocalChanges(order.localId);
    });
  }

  Future<ApiResponse> _request(
    SyncOperation operation,
    Order order,
    Json body,
  ) => switch (operation) {
    SyncOperation.create => _api.post(ordersPath, body: body),
    SyncOperation.update => _api.put(
      '$ordersPath/${order.serverUuid}',
      body: {...body, 'version': order.version},
    ),
    SyncOperation.status => _api.patch(
      '$ordersPath/${order.serverUuid}/status',
      body: {...body, 'version': order.version},
    ),
    SyncOperation.delete => throw UnsupportedError('delete is not queued yet'),
  };

  /// Looks for the order a previous, unanswered create may have made. The list
  /// is newest first, so it stops at the first order older than the local one.
  /// An order already linked to a local one is somebody else's.
  Future<Json?> _findSentCreate(Order order, Json sent) async {
    final earliest = order.createdAt.subtract(_clockSkew);
    final claimed = {
      for (final o in await _db.select(_db.orders).get()) ?o.serverUuid,
    };
    for (var page = 1; ; page++) {
      final response = await _api.get(
        ordersPath,
        query: {
          'page': page,
          'per_page': 100,
          'customer_uuid': sent['customer_uuid'],
        },
      );
      for (final row in response.list) {
        if (DateTime.parse(row['created_at']! as String).isBefore(earliest)) {
          return null;
        }
        final uuid = row['uuid']! as String;
        if (claimed.contains(uuid) || !_sameNotes(row, sent)) continue;
        final Json detail;
        try {
          detail = (await _api.get('$ordersPath/$uuid')).object;
        } on NotFoundException {
          continue;
        }
        if (_sameItems(detail, sent)) return detail;
      }
      if (!(response.meta?.hasNextPage ?? false)) return null;
    }
  }

  bool _sameNotes(Json server, Json sent) =>
      ((server['notes'] as String?) ?? '').trim() ==
      ((sent['notes'] as String?) ?? '').trim();

  bool _sameItems(Json server, Json sent) {
    List<String> keys(List<Object?> items) => [
      for (final item in items.cast<Json>())
        '${item['product_uuid']}:${item['quantity']}',
    ]..sort();
    return keys(server['items'] as List<Object?>? ?? const []).join(',') ==
        keys(sent['items']! as List<Object?>).join(',');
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

  /// The 409 does not carry the server's order, so it is fetched to put it next
  /// to the local one. A failure here is not the order's problem: the conflict
  /// screen fetches it again, and falls back on this copy when offline.
  Future<void> _keepServerCopy(QueuedOperation operation) async {
    final order = await _order(operation.orderLocalId);
    if (order == null) return;
    try {
      final response = await _api.get('$ordersPath/${order.serverUuid}');
      await _storeServerCopy(operation.orderLocalId, response.object);
    } on ApiException {
      return;
    }
  }

  Future<void> _storeServerCopy(String localId, Json server) =>
      (_db.update(_db.orders)..where((o) => o.localId.equals(localId))).write(
        OrdersCompanion(serverSnapshot: Value(jsonEncode(server))),
      );

  /// Brings the server's order up to date for the conflict screen. Offline, the
  /// copy kept when the conflict happened is used instead.
  Future<OrderConflict> fetchConflict(String localId) async {
    final order = await _order(localId);
    if (order == null) throw StateError('Unknown order $localId');
    final Json server;
    try {
      server = (await _api.get('$ordersPath/${order.serverUuid}')).object;
      await _storeServerCopy(localId, server);
    } on NotFoundException {
      await (_db.update(_db.orders)..where((o) => o.localId.equals(localId)))
          .write(const OrdersCompanion(serverSnapshot: Value(null)));
      return const OrderConflict(server: null, canKeepMine: false);
    } on NetworkException {
      final kept = order.serverSnapshot;
      if (kept == null) rethrow;
      return _conflictWith(order, jsonDecode(kept) as Json);
    }
    return _conflictWith(order, server);
  }

  Future<OrderConflict> _conflictWith(Order order, Json server) async =>
      OrderConflict(
        server: OrderSnapshot.fromJson(server),
        canKeepMine: await _acceptsLocalChange(order, server),
      );

  /// Whether the oldest queued change would go through against [server]: the
  /// order must be in the state the change starts from, and ahead of the
  /// version the app has (otherwise the same request fails the same way).
  Future<bool> _acceptsLocalChange(Order order, Json server) async {
    final head =
        await (_db.select(_db.syncQueue)
              ..where((q) => q.orderLocalId.equals(order.localId))
              ..orderBy([(q) => OrderingTerm.asc(q.id)])
              ..limit(1))
            .getSingleOrNull();
    if (head == null) return false;
    final startsFrom = switch (head.operation) {
      SyncOperation.update => OrderStatus.draft,
      SyncOperation.status => switch ((jsonDecode(head.payload)
          as Json)['status']) {
        'sent' => OrderStatus.draft,
        'invoiced' => OrderStatus.sent,
        _ => null,
      },
      _ => null,
    };
    return startsFrom != null &&
        server['status'] == startsFrom.name &&
        (server['version']! as int) > (order.version ?? 0);
  }

  /// Sends the local change again, now against the server's version.
  Future<void> keepMine(String localId) => _db.transaction(() async {
    final order = await _conflicted(localId);
    final server = jsonDecode(order.serverSnapshot!) as Json;
    if (!await _acceptsLocalChange(order, server)) {
      throw StateError('The server no longer accepts this change');
    }
    await (_db.update(
      _db.orders,
    )..where((o) => o.localId.equals(localId))).write(
      OrdersCompanion(
        version: Value(server['version']! as int),
        syncStatus: const Value(SyncStatus.pending),
        serverSnapshot: const Value(null),
      ),
    );
    await (_db.update(
      _db.syncQueue,
    )..where((q) => q.orderLocalId.equals(localId))).write(
      const SyncQueueCompanion(
        attempts: Value(0),
        nextAttemptAt: Value(null),
        lastError: Value(null),
        sendingSince: Value(null),
      ),
    );
  });

  /// Drops the local changes and takes the server's order as it is.
  Future<void> useServer(String localId) => _db.transaction(() async {
    final order = await _conflicted(localId);
    await (_db.delete(
      _db.syncQueue,
    )..where((q) => q.orderLocalId.equals(localId))).go();
    await _writeServer(
      jsonDecode(order.serverSnapshot!) as Json,
      localId: localId,
    );
  });

  /// For an order the server no longer has: nothing is left to keep.
  Future<void> discard(String localId) => _db.transaction(() async {
    await _conflicted(localId, needsServerCopy: false);
    await _db.orders.deleteWhere((o) => o.localId.equals(localId));
  });

  Future<Order> _conflicted(
    String localId, {
    bool needsServerCopy = true,
  }) async {
    final order = await _order(localId);
    if (order == null ||
        order.syncStatus != SyncStatus.conflict ||
        (needsServerCopy && order.serverSnapshot == null)) {
      throw StateError('Order $localId has no conflict to resolve');
    }
    return order;
  }

  Future<void> _markConflict(QueuedOperation operation) =>
      (_db.update(_db.orders)
            ..where((o) => o.localId.equals(operation.orderLocalId)))
          .write(const OrdersCompanion(syncStatus: Value(SyncStatus.conflict)));
}

extension on List<QueuedOperation> {
  Iterable<QueuedOperation> due(DateTime now) =>
      where((q) => q.nextAttemptAt?.isAfter(now) != true);
}

@riverpod
Stream<OrderDetail?> orderDetail(Ref ref, String localId) =>
    ref.watch(ordersRepositoryProvider).watchOrder(localId);

@riverpod
Future<OrderConflict> orderConflict(Ref ref, String localId) =>
    ref.watch(ordersRepositoryProvider).fetchConflict(localId);

@riverpod
Stream<int> pendingOrders(Ref ref) =>
    ref.watch(ordersRepositoryProvider).watchPendingCount();

@Riverpod(keepAlive: true)
OrdersRepository ordersRepository(Ref ref) => OrdersRepository(
  api: ref.watch(apiClientProvider),
  db: ref.watch(appDatabaseProvider),
);
