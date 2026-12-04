import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:field_orders/core/database/app_database.dart';
import 'package:field_orders/core/database/enums.dart';
import 'package:field_orders/core/money.dart';
import 'package:field_orders/core/network/api_client.dart';
import 'package:field_orders/core/network/api_response.dart';
import 'package:field_orders/features/orders/data/orders_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockApiClient extends Mock implements ApiClient {}

Json _serverOrder(
  String uuid, {
  String status = 'draft',
  String total = '56.70',
  int version = 1,
  String createdAt = '2026-12-04T10:00:00-03:00',
}) => {
  'uuid': uuid,
  'status': status,
  'customer': {
    'uuid': 'customer-1',
    'name': 'Mercado Bom Preço Ltda',
    'document': '12.345.678/0001-90',
  },
  'seller': {'uuid': 'user-1', 'name': 'Sam Seller'},
  'notes': null,
  'total': total,
  'version': version,
  'created_at': createdAt,
  'updated_at': createdAt,
};

ApiResponse _page(List<Json> rows, {int page = 1, int last = 1}) => ApiResponse(
  statusCode: 200,
  data: rows,
  meta: PageMeta(
    currentPage: page,
    perPage: 20,
    total: rows.length,
    lastPage: last,
  ),
);

void main() {
  late AppDatabase db;
  late _MockApiClient api;
  late OrdersRepository repository;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    api = _MockApiClient();
    repository = OrdersRepository(api: api, db: db);
  });
  tearDown(() => db.close());

  void serve(ApiResponse response) {
    when(() => api.get(any(), query: any(named: 'query')))
        .thenAnswer((_) async => response);
  }

  Future<void> insertLocal(
    String localId, {
    required SyncStatus syncStatus,
    String? serverUuid,
    String total = '10.00',
  }) {
    final now = DateTime.utc(2026, 12, 4, 9);
    return db
        .into(db.orders)
        .insert(
          OrdersCompanion.insert(
            localId: localId,
            serverUuid: Value(serverUuid),
            customerUuid: 'customer-1',
            customerName: 'Mercado Bom Preço Ltda',
            status: OrderStatus.draft,
            total: Money.parse(total),
            syncStatus: syncStatus,
            createdAt: now,
            updatedAt: now,
          ),
        );
  }

  test('stores the page as synced orders and reports the next page', () async {
    serve(_page([_serverOrder('s1')], last: 2));

    final hasMore = await repository.fetchPage(1);

    expect(hasMore, isTrue);
    final order = (await db.select(db.orders).get()).single;
    expect(order.localId, 's1');
    expect(order.serverUuid, 's1');
    expect(order.customerName, 'Mercado Bom Preço Ltda');
    expect(order.total, const Money.fromCents(5670));
    expect(order.version, 1);
    expect(order.syncStatus, SyncStatus.synced);
  });

  test('says there is no next page on the last one', () async {
    serve(_page([_serverOrder('s1')]));

    expect(await repository.fetchPage(1), isFalse);
  });

  test('asks the server for the page and the status filter', () async {
    serve(_page([]));

    await repository.fetchPage(2, status: OrderStatus.sent);

    verify(
      () => api.get(
        '/orders',
        query: {'page': 2, 'per_page': 20, 'status': 'sent'},
      ),
    ).called(1);
  });

  test('updates an order that is already synced', () async {
    await insertLocal(
      'local-1',
      serverUuid: 's1',
      syncStatus: SyncStatus.synced,
    );
    serve(
      _page([_serverOrder('s1', status: 'sent', total: '99.00', version: 3)]),
    );

    await repository.fetchPage(1);

    final order = (await db.select(db.orders).get()).single;
    expect(order.localId, 'local-1');
    expect(order.status, OrderStatus.sent);
    expect(order.total, const Money.fromCents(9900));
    expect(order.version, 3);
  });

  for (final status in [SyncStatus.pending, SyncStatus.conflict]) {
    test('does not overwrite a ${status.name} order', () async {
      await insertLocal('local-1', serverUuid: 's1', syncStatus: status);
      serve(_page([_serverOrder('s1', total: '99.00', version: 3)]));

      await repository.fetchPage(1);

      final order = (await db.select(db.orders).get()).single;
      expect(order.total, const Money.fromCents(1000));
      expect(order.syncStatus, status);
    });
  }

  test('lists newest first and can filter by status', () async {
    serve(
      _page([
        _serverOrder('old', createdAt: '2026-12-01T10:00:00-03:00'),
        _serverOrder(
          'new',
          status: 'sent',
          createdAt: '2026-12-03T10:00:00-03:00',
        ),
      ]),
    );
    await repository.fetchPage(1);

    final all = await repository.watchOrders().first;
    final sent = await repository.watchOrders(status: OrderStatus.sent).first;

    expect([for (final o in all) o.localId], ['new', 'old']);
    expect([for (final o in sent) o.localId], ['new']);
  });
}
