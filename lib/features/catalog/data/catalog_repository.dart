import 'package:drift/drift.dart';
import 'package:field_orders/core/database/app_database.dart';
import 'package:field_orders/core/database/database_provider.dart';
import 'package:field_orders/core/money.dart';
import 'package:field_orders/core/network/api_client.dart';
import 'package:field_orders/core/network/api_client_provider.dart';
import 'package:field_orders/core/network/api_response.dart';
import 'package:field_orders/features/auth/domain/auth_state.dart';
import 'package:field_orders/features/catalog/domain/catalog_entry.dart';
import 'package:field_orders/features/auth/presentation/auth_notifier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'catalog_repository.g.dart';

class CatalogRepository {
  CatalogRepository({required this._api, required this._db});

  static const _pageSize = 100;

  final ApiClient _api;
  final AppDatabase _db;

  Stream<List<CatalogCustomer>> watchCustomers() {
    final query = _db.select(_db.customers)
      ..orderBy([(c) => OrderingTerm.asc(c.name)]);
    return query.watch().map(
      (rows) => [
        for (final row in rows) CatalogCustomer(uuid: row.uuid, name: row.name),
      ],
    );
  }

  /// Inactive products stay cached but cannot go into a new order.
  Stream<List<CatalogProduct>> watchActiveProducts() {
    final query = _db.select(_db.products)
      ..where((p) => p.active.equals(true))
      ..orderBy([(p) => OrderingTerm.asc(p.name)]);
    return query.watch().map(
      (rows) => [
        for (final row in rows)
          CatalogProduct(uuid: row.uuid, name: row.name, price: row.price),
      ],
    );
  }

  /// Fetches both lists before writing anything, so a failure halfway keeps the
  /// old cache instead of a mix.
  Future<void> refresh() async {
    final customers = await _fetchAll('/candidate/customers');
    final products = await _fetchAll('/candidate/products');

    await _db.transaction(() async {
      final customerRows = customers.map(_customerFrom).toList();
      final productRows = products.map(_productFrom).toList();

      await _db.batch((batch) {
        batch.insertAllOnConflictUpdate(_db.customers, customerRows);
        batch.insertAllOnConflictUpdate(_db.products, productRows);
      });
      // Orders keep their own copy of customer and item names.
      await _db.customers.deleteWhere(
        (c) => c.uuid.isNotIn([for (final row in customerRows) row.uuid.value]),
      );
      await _db.products.deleteWhere(
        (p) => p.uuid.isNotIn([for (final row in productRows) row.uuid.value]),
      );
    });
  }

  Future<List<Json>> _fetchAll(String path) async {
    final rows = <Json>[];
    var page = 1;
    while (true) {
      final response = await _api.get(
        path,
        query: {'page': page, 'per_page': _pageSize},
      );
      rows.addAll(response.list);
      if (!(response.meta?.hasNextPage ?? false)) return rows;
      page++;
    }
  }

  CustomersCompanion _customerFrom(Json json) => CustomersCompanion.insert(
    uuid: json['uuid']! as String,
    name: json['name']! as String,
    document: json['document']! as String,
    city: json['city']! as String,
    state: json['state']! as String,
    phone: Value(json['phone'] as String?),
  );

  ProductsCompanion _productFrom(Json json) => ProductsCompanion.insert(
    uuid: json['uuid']! as String,
    sku: json['sku']! as String,
    name: json['name']! as String,
    unit: json['unit']! as String,
    price: Money.parse(json['price']! as String),
    active: json['active']! as bool,
  );
}

@Riverpod(keepAlive: true)
CatalogRepository catalogRepository(Ref ref) => CatalogRepository(
  api: ref.watch(apiClientProvider),
  db: ref.watch(appDatabaseProvider),
);

// Written by hand: the generator cannot see the row classes that drift
// generates, so it cannot resolve these return types.
final customersProvider = StreamProvider.autoDispose<List<CatalogCustomer>>(
  (ref) => ref.watch(catalogRepositoryProvider).watchCustomers(),
);

final activeProductsProvider = StreamProvider.autoDispose<List<CatalogProduct>>(
  (ref) => ref.watch(catalogRepositoryProvider).watchActiveProducts(),
);

/// Runs once per signed-in session, started from `main`. Offline just leaves
/// the cache as it is.
@Riverpod(keepAlive: true)
Future<void> catalogRefresh(Ref ref) async {
  final signedIn = ref.watch(
    authProvider.select((auth) => auth.value is SignedIn),
  );
  if (!signedIn) return;
  await ref.read(catalogRepositoryProvider).refresh();
}
