import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:field_orders/core/database/app_database.dart';
import 'package:field_orders/core/database/enums.dart';
import 'package:field_orders/core/money.dart';
import 'package:field_orders/core/network/api_client.dart';
import 'package:field_orders/core/network/api_exception.dart';
import 'package:field_orders/core/network/api_response.dart';
import 'package:field_orders/features/orders/data/orders_repository.dart';
import 'package:field_orders/features/orders/domain/order_draft.dart';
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

  group('writing offline', () {
    OrderDraft draft({int quantity = 2, String? notes}) => OrderDraft(
      customerUuid: 'customer-1',
      customerName: 'Mercado Bom Preço Ltda',
      notes: notes,
      items: [
        DraftItem(
          productUuid: 'product-1',
          productName: 'Coffee',
          unitPrice: Money.parse('18.90'),
          quantity: quantity,
        ),
      ],
    );

    Json serverDetail(String uuid, {int version = 1}) => {
      ..._serverOrder(uuid, total: '37.80', version: version),
      'items': [
        {
          'product_uuid': 'product-1',
          'product_name': 'Coffee',
          'quantity': 2,
          'unit_price': '18.90',
          'total': '37.80',
          'position': 1,
        },
      ],
    };

    Future<List<QueuedOperation>> queue() => db.select(db.syncQueue).get();

    test('creating saves the order and queues it together', () async {
      final localId = await repository.createOrder(draft());

      final order = (await db.select(db.orders).get()).single;
      expect(order.localId, localId);
      expect(order.serverUuid, isNull);
      expect(order.syncStatus, SyncStatus.pending);
      expect(order.total, const Money.fromCents(3780));
      expect(await db.select(db.orderItems).get(), hasLength(1));
      final queued = (await queue()).single;
      expect(queued.operation, SyncOperation.create);
      expect(queued.orderLocalId, localId);
    });

    test(
      'editing an order that was never sent changes the queued create',
      () async {
        final localId = await repository.createOrder(draft());

        await repository.updateOrder(
          localId,
          draft(quantity: 5, notes: 'Early'),
        );

        final queued = (await queue()).single;
        expect(queued.operation, SyncOperation.create);
        expect(queued.payload, contains('"quantity":5'));
        final order = (await db.select(db.orders).get()).single;
        expect(order.total, const Money.fromCents(9450));
        expect(order.notes, 'Early');
      },
    );

    test('editing a synced order queues one update, then reuses it', () async {
      await insertLocal(
        'local-1',
        serverUuid: 's1',
        syncStatus: SyncStatus.synced,
      );

      await repository.updateOrder('local-1', draft());
      await repository.updateOrder('local-1', draft(quantity: 3));

      final queued = (await queue()).single;
      expect(queued.operation, SyncOperation.update);
      expect(queued.payload, contains('"quantity":3'));
      final order = (await db.select(db.orders).get()).single;
      expect(order.syncStatus, SyncStatus.pending);
    });

    test('refuses to edit an order that is no longer a draft', () async {
      await insertLocal('local-1', syncStatus: SyncStatus.synced);
      await (db.update(db.orders))
          .write(const OrdersCompanion(status: Value(OrderStatus.sent)));

      expect(
        () => repository.updateOrder('local-1', draft()),
        throwsStateError,
      );
    });

    test('a sent create stores the server ids and empties the queue', () async {
      final localId = await repository.createOrder(draft());
      when(() => api.post(any(), body: any(named: 'body'))).thenAnswer(
        (_) async => ApiResponse(statusCode: 201, data: serverDetail('s1')),
      );

      await repository.syncPending();

      final order = (await db.select(db.orders).get()).single;
      expect(order.localId, localId);
      expect(order.serverUuid, 's1');
      expect(order.version, 1);
      expect(order.syncStatus, SyncStatus.synced);
      expect(await queue(), isEmpty);
      verify(
        () => api.post(
          '/orders',
          body: {
            'customer_uuid': 'customer-1',
            'notes': null,
            'items': [
              {'product_uuid': 'product-1', 'quantity': 2},
            ],
          },
        ),
      ).called(1);
    });

    test('an update carries the order version', () async {
      await insertLocal(
        'local-1',
        serverUuid: 's1',
        syncStatus: SyncStatus.synced,
      );
      await (db.update(db.orders))
          .write(const OrdersCompanion(version: Value(4)));
      await repository.updateOrder('local-1', draft());
      when(() => api.put(any(), body: any(named: 'body'))).thenAnswer(
        (_) async =>
            ApiResponse(statusCode: 200, data: serverDetail('s1', version: 5)),
      );

      await repository.syncPending();

      final body =
          verify(() => api.put('/orders/s1', body: captureAny(named: 'body')))
                  .captured
                  .single
              as Json;
      expect(body['version'], 4);
      expect((await db.select(db.orders).get()).single.version, 5);
      expect(await queue(), isEmpty);
    });

    test('keeps the queue when the network is down', () async {
      await repository.createOrder(draft());
      when(() => api.post(any(), body: any(named: 'body')))
          .thenThrow(const NetworkException('offline'));

      await repository.syncPending();

      expect(await queue(), hasLength(1));
      final order = (await db.select(db.orders).get()).single;
      expect(order.syncStatus, SyncStatus.pending);
      // The request may have reached the server, so the row says so.
      expect((await queue()).single.sendingSince, isNotNull);
    });

    test(
      'a conflict marks only that order and the others still go out',
      () async {
        await insertLocal(
          'local-1',
          serverUuid: 's1',
          syncStatus: SyncStatus.synced,
        );
        await repository.updateOrder('local-1', draft());
        final newId = await repository.createOrder(draft());
        when(() => api.put(any(), body: any(named: 'body')))
            .thenThrow(const ConflictException('stale'));
        when(() => api.post(any(), body: any(named: 'body'))).thenAnswer(
          (_) async => ApiResponse(statusCode: 201, data: serverDetail('s2')),
        );

        await repository.syncPending();

        final orders = {
          for (final o in await db.select(db.orders).get()) o.localId: o,
        };
        expect(orders['local-1']!.syncStatus, SyncStatus.conflict);
        expect(orders[newId]!.syncStatus, SyncStatus.synced);
        expect(await queue(), hasLength(1));
      },
    );

    test('a rejected order keeps the message and stays queued', () async {
      await repository.createOrder(draft());
      when(() => api.post(any(), body: any(named: 'body')))
          .thenThrow(const ValidationException('Invalid item', {}));

      await repository.syncPending();

      final queued = (await queue()).single;
      expect(queued.lastError, 'Invalid item');
      expect(queued.sendingSince, isNull);
    });

    test('opening an order does not overwrite local edits', () async {
      await insertLocal(
        'local-1',
        serverUuid: 's1',
        syncStatus: SyncStatus.pending,
      );
      when(() => api.get('/orders/s1')).thenAnswer(
        (_) async => ApiResponse(statusCode: 200, data: serverDetail('s1')),
      );

      await repository.fetchDetail('local-1');

      final order = (await db.select(db.orders).get()).single;
      expect(order.total, const Money.fromCents(1000));
      expect(await db.select(db.orderItems).get(), isEmpty);
    });

    test('opening a synced order stores its items', () async {
      await insertLocal(
        'local-1',
        serverUuid: 's1',
        syncStatus: SyncStatus.synced,
      );
      when(() => api.get('/orders/s1')).thenAnswer(
        (_) async => ApiResponse(statusCode: 200, data: serverDetail('s1')),
      );

      await repository.fetchDetail('local-1');

      final detail = (await repository.watchOrder('local-1').first)!;
      expect(detail.items.single.productName, 'Coffee');
      expect(detail.order.total, const Money.fromCents(3780));
    });
  });

  group('changing status', () {
    Json serverOrder(String uuid, {required String status, int version = 1}) =>
        _serverOrder(uuid, status: status, version: version);

    Future<List<QueuedOperation>> queue() => db.select(db.syncQueue).get();

    test('moves the order and queues the change', () async {
      await insertLocal(
        'local-1',
        serverUuid: 's1',
        syncStatus: SyncStatus.synced,
      );

      await repository.changeStatus('local-1', OrderStatus.sent);

      final order = (await db.select(db.orders).get()).single;
      expect(order.status, OrderStatus.sent);
      expect(order.syncStatus, SyncStatus.pending);
      final queued = (await queue()).single;
      expect(queued.operation, SyncOperation.status);
      expect(queued.payload, '{"status":"sent"}');
    });

    test('only allows draft to sent and sent to invoiced', () async {
      await insertLocal('local-1', syncStatus: SyncStatus.synced);

      expect(
        () => repository.changeStatus('local-1', OrderStatus.invoiced),
        throwsStateError,
      );
      await repository.changeStatus('local-1', OrderStatus.sent);
      expect(
        () => repository.changeStatus('local-1', OrderStatus.draft),
        throwsStateError,
      );
    });

    test('sends the version the order has when the request goes out', () async {
      await insertLocal(
        'local-1',
        serverUuid: 's1',
        syncStatus: SyncStatus.synced,
      );
      await (db.update(db.orders))
          .write(const OrdersCompanion(version: Value(6)));
      await repository.changeStatus('local-1', OrderStatus.sent);
      when(() => api.patch(any(), body: any(named: 'body'))).thenAnswer(
        (_) async => ApiResponse(
          statusCode: 200,
          data: serverOrder('s1', status: 'sent', version: 7),
        ),
      );

      await repository.syncPending();

      verify(
        () => api.patch(
          '/orders/s1/status',
          body: {'status': 'sent', 'version': 6},
        ),
      ).called(1);
      final order = (await db.select(db.orders).get()).single;
      expect(order.status, OrderStatus.sent);
      expect(order.version, 7);
      expect(order.syncStatus, SyncStatus.synced);
      expect(await queue(), isEmpty);
    });

    test('an order created and sent offline goes out in that order', () async {
      final localId = await repository.createOrder(
        const OrderDraft(
          customerUuid: 'customer-1',
          customerName: 'Mercado Bom Preço Ltda',
          items: [
            DraftItem(
              productUuid: 'product-1',
              productName: 'Coffee',
              unitPrice: Money.fromCents(1890),
              quantity: 2,
            ),
          ],
        ),
      );
      await repository.changeStatus(localId, OrderStatus.sent);
      when(() => api.post(any(), body: any(named: 'body'))).thenAnswer(
        (_) async => ApiResponse(
          statusCode: 201,
          data: serverOrder('s1', status: 'draft'),
        ),
      );
      when(() => api.patch(any(), body: any(named: 'body'))).thenAnswer(
        (_) async => ApiResponse(
          statusCode: 200,
          data: serverOrder('s1', status: 'sent', version: 2),
        ),
      );

      await repository.syncPending();

      final order = (await db.select(db.orders).get()).single;
      expect(order.status, OrderStatus.sent);
      expect(order.syncStatus, SyncStatus.synced);
      verifyInOrder([
        () => api.post('/orders', body: any(named: 'body')),
        () => api.patch(
          '/orders/s1/status',
          body: {'status': 'sent', 'version': 1},
        ),
      ]);
    });

    test(
      'the created order stays sent while its status change waits',
      () async {
        final localId = await repository.createOrder(
          const OrderDraft(
            customerUuid: 'customer-1',
            customerName: 'Mercado Bom Preço Ltda',
            items: [
              DraftItem(
                productUuid: 'product-1',
                productName: 'Coffee',
                unitPrice: Money.fromCents(1890),
                quantity: 2,
              ),
            ],
          ),
        );
        await repository.changeStatus(localId, OrderStatus.sent);
        when(() => api.post(any(), body: any(named: 'body'))).thenAnswer(
          (_) async => ApiResponse(
            statusCode: 201,
            data: serverOrder('s1', status: 'draft'),
          ),
        );
        when(() => api.patch(any(), body: any(named: 'body')))
            .thenThrow(const NetworkException('offline'));

        await repository.syncPending();

        // The create response says draft; the queued change says sent.
        final order = (await db.select(db.orders).get()).single;
        expect(order.serverUuid, 's1');
        expect(order.status, OrderStatus.sent);
        expect(order.syncStatus, SyncStatus.pending);
        expect(await queue(), hasLength(1));
      },
    );

    test('a refused invoice marks the order as a conflict', () async {
      await insertLocal(
        'local-1',
        serverUuid: 's1',
        syncStatus: SyncStatus.synced,
      );
      await (db.update(db.orders))
          .write(const OrdersCompanion(status: Value(OrderStatus.sent)));
      await repository.changeStatus('local-1', OrderStatus.invoiced);
      when(() => api.patch(any(), body: any(named: 'body')))
          .thenThrow(const ForbiddenException('Admins only'));

      await repository.syncPending();

      final order = (await db.select(db.orders).get()).single;
      expect(order.syncStatus, SyncStatus.conflict);
    });
  });
}
