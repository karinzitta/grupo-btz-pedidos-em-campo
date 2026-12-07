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
import 'package:field_orders/features/orders/data/orders_store.dart';
import 'package:field_orders/features/orders/domain/order_conflict.dart';
import 'package:field_orders/features/orders/domain/order_snapshot.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'conflict_resolver.g.dart';

/// What the user can do with an order the server and the device disagree on.
class ConflictResolver {
  ConflictResolver({
    required this._api,
    required this._db,
    required this._store,
  });

  final ApiClient _api;
  final AppDatabase _db;
  final OrdersStore _store;

  /// Brings the server's order up to date for the conflict screen. Offline, the
  /// copy kept when the conflict happened is used instead.
  Future<OrderConflict> fetchConflict(String localId) async {
    final order = await _store.order(localId);
    if (order == null) throw StateError('Unknown order $localId');
    final Json server;
    try {
      server = (await _api.get('$ordersPath/${order.serverUuid}')).object;
      await _store.storeServerCopy(localId, server);
    } on NotFoundException {
      await _store.updateOrder(
        localId,
        const OrdersCompanion(serverSnapshot: Value(null)),
      );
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
    await _store.updateOrder(
      localId,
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
    await _store.writeServer(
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
    final order = await _store.order(localId);
    if (order == null ||
        order.syncStatus != SyncStatus.conflict ||
        (needsServerCopy && order.serverSnapshot == null)) {
      throw StateError('Order $localId has no conflict to resolve');
    }
    return order;
  }
}

@riverpod
Future<OrderConflict> orderConflict(Ref ref, String localId) =>
    ref.watch(conflictResolverProvider).fetchConflict(localId);

@Riverpod(keepAlive: true)
ConflictResolver conflictResolver(Ref ref) => ConflictResolver(
  api: ref.watch(apiClientProvider),
  db: ref.watch(appDatabaseProvider),
  store: ref.watch(ordersStoreProvider),
);
