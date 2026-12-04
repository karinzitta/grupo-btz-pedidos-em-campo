import 'package:drift/drift.dart';
import 'package:field_orders/core/database/app_database.dart';
import 'package:field_orders/core/database/database_provider.dart';
import 'package:field_orders/core/database/enums.dart';
import 'package:field_orders/core/money.dart';
import 'package:field_orders/core/network/api_client.dart';
import 'package:field_orders/core/network/api_client_provider.dart';
import 'package:field_orders/core/network/api_response.dart';
import 'package:field_orders/core/network/api_routes.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'orders_repository.g.dart';

class OrdersRepository {
  OrdersRepository({required this._api, required this._db});

  static const pageSize = 20;

  final ApiClient _api;
  final AppDatabase _db;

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
      final customer = json['customer']! as Json;
      await _db
          .into(_db.orders)
          .insertOnConflictUpdate(
            OrdersCompanion.insert(
              localId: existing?.localId ?? serverUuid,
              serverUuid: Value(serverUuid),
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
    }
  }
}

@Riverpod(keepAlive: true)
OrdersRepository ordersRepository(Ref ref) => OrdersRepository(
  api: ref.watch(apiClientProvider),
  db: ref.watch(appDatabaseProvider),
);
