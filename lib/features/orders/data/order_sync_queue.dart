import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:field_orders/core/database/app_database.dart';
import 'package:field_orders/core/database/database_provider.dart';
import 'package:field_orders/core/database/enums.dart';
import 'package:field_orders/core/network/api_client.dart';
import 'package:field_orders/core/network/api_client_provider.dart';
import 'package:field_orders/core/network/api_exception.dart';
import 'package:field_orders/core/network/api_response.dart';
import 'package:field_orders/core/network/api_routes.dart';
import 'package:field_orders/core/sync/retry_delay.dart';
import 'package:field_orders/features/orders/data/orders_store.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'order_sync_queue.g.dart';

/// Sends the changes made on the device to the server.
class OrderSyncQueue {
  OrderSyncQueue({
    required this._api,
    required this._db,
    required this._store,
    this._now = DateTime.now,
  });

  /// The largest page the API serves.
  static const _maxPageSize = 100;

  /// How far the device clock may be ahead of the server's, when deciding
  /// whether an order on the server is older than the one being sent.
  static const _clockSkew = Duration(minutes: 10);

  final ApiClient _api;
  final AppDatabase _db;
  final OrdersStore _store;
  final DateTime Function() _now;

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
        if (!await _alreadyApplied(next)) await _holdForUser(next);
      } on ForbiddenException {
        // Only an admin can invoice. The local change cannot be sent, so the
        // order needs the same way out as a conflict.
        await _holdForUser(next);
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

  /// A status change that reached the server but whose answer was lost comes
  /// back as a 409 on the next try, because the version has moved. When the
  /// server is already where the change was taking the order, there is nothing
  /// for the user to resolve.
  Future<bool> _alreadyApplied(QueuedOperation operation) async {
    if (operation.operation != SyncOperation.status) return false;
    final order = await _store.order(operation.orderLocalId);
    if (order == null) return false;
    final Json server;
    try {
      server = (await _api.get('$ordersPath/${order.serverUuid}')).object;
    } on ApiException {
      return false;
    }
    final wanted = (jsonDecode(operation.payload) as Json)['status'];
    if (server['status'] != wanted) return false;
    await _acceptServerAnswer(operation, order.localId, server);
    return true;
  }

  Future<void> _holdForUser(QueuedOperation operation) async {
    await _markConflict(operation);
    await _keepServerCopy(operation);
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
    await _store.updateQueued(
      operation.id,
      SyncQueueCompanion(
        attempts: Value(attempts),
        nextAttemptAt: Value(_now().add(wait)),
      ),
    );
  }

  Future<void> _send(QueuedOperation operation) async {
    final order = await _store.order(operation.orderLocalId);
    if (order == null) {
      await _store.deleteQueued(operation.id);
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
      await _store.updateQueued(
        operation.id,
        SyncQueueCompanion(sendingSince: Value(_now())),
      );
      try {
        response = await _request(operation.operation, order, body);
      } on RateLimitedException {
        // A 429 means the request was refused, so there is nothing to wonder
        // about.
        await _store.updateQueued(
          operation.id,
          const SyncQueueCompanion(sendingSince: Value(null)),
        );
        rethrow;
      }
    }
    await _acceptServerAnswer(operation, order.localId, response.object);
  }

  Future<void> _acceptServerAnswer(
    QueuedOperation operation,
    String localId,
    Json server,
  ) => _db.transaction(() async {
    await _store.writeServer(server, localId: localId);
    await _store.deleteQueued(operation.id);
    await _keepLocalChanges(localId);
  });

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
          'per_page': _maxPageSize,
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
    await _store.updateOrder(
      localId,
      OrdersCompanion(
        syncStatus: const Value(SyncStatus.pending),
        status: lastStatus == null
            ? const Value.absent()
            : Value(OrderStatus.values.byName(lastStatus)),
      ),
    );
  }

  Future<void> _rejected(QueuedOperation operation, String message) =>
      _store.updateQueued(
        operation.id,
        SyncQueueCompanion(
          lastError: Value(message),
          sendingSince: const Value(null),
        ),
      );

  /// The 409 does not carry the server's order, so it is fetched to put it next
  /// to the local one. A failure here is not the order's problem: the conflict
  /// screen fetches it again, and falls back on this copy when offline.
  Future<void> _keepServerCopy(QueuedOperation operation) async {
    final order = await _store.order(operation.orderLocalId);
    if (order == null) return;
    try {
      final response = await _api.get('$ordersPath/${order.serverUuid}');
      await _store.storeServerCopy(operation.orderLocalId, response.object);
    } on ApiException {
      return;
    }
  }

  Future<void> _markConflict(QueuedOperation operation) => _store.updateOrder(
    operation.orderLocalId,
    const OrdersCompanion(syncStatus: Value(SyncStatus.conflict)),
  );
}

extension on List<QueuedOperation> {
  Iterable<QueuedOperation> due(DateTime now) =>
      where((q) => q.nextAttemptAt?.isAfter(now) != true);
}

@Riverpod(keepAlive: true)
OrderSyncQueue orderSyncQueue(Ref ref) => OrderSyncQueue(
  api: ref.watch(apiClientProvider),
  db: ref.watch(appDatabaseProvider),
  store: ref.watch(ordersStoreProvider),
);
