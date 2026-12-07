import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:field_orders/core/database/app_database.dart';
import 'package:field_orders/core/database/enums.dart';
import 'package:field_orders/core/money.dart';
import 'package:field_orders/core/network/api_client.dart';
import 'package:field_orders/core/network/api_exception.dart';
import 'package:field_orders/core/network/api_response.dart';
import 'package:field_orders/features/orders/data/conflict_resolver.dart';
import 'package:field_orders/features/orders/data/order_sync_queue.dart';
import 'package:field_orders/features/orders/data/orders_repository.dart';
import 'package:field_orders/features/orders/data/orders_store.dart';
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
  late OrderSyncQueue syncQueue;
  late ConflictResolver resolver;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    api = _MockApiClient();
    final store = OrdersStore(db);
    repository = OrdersRepository(api: api, db: db, store: store);
    syncQueue = OrderSyncQueue(api: api, db: db, store: store);
    resolver = ConflictResolver(api: api, db: db, store: store);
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
    String customerName = 'Mercado Bom Preço Ltda',
  }) {
    final now = DateTime.utc(2026, 12, 4, 9);
    return db
        .into(db.orders)
        .insert(
          OrdersCompanion.insert(
            localId: localId,
            serverUuid: Value(serverUuid),
            customerUuid: 'customer-1',
            customerName: customerName,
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

  group('searching by customer', () {
    Future<List<String>> found(String search, {OrderStatus? status}) async {
      final orders = await repository
          .watchOrders(status: status, search: search)
          .first;
      return [for (final order in orders) order.localId];
    }

    setUp(() async {
      await insertLocal(
        'bom',
        syncStatus: SyncStatus.synced,
        customerName: 'Mercado Bom Preço Ltda',
      );
      await insertLocal(
        'silva',
        syncStatus: SyncStatus.synced,
        customerName: 'Atacado Silva',
      );
      await insertLocal(
        'half',
        syncStatus: SyncStatus.synced,
        customerName: '50%_Off Store',
      );
    });

    test('finds part of the name whatever the case', () async {
      expect(await found('SILVA'), ['silva']);
      expect(await found('mercado bom'), ['bom']);
    });

    test('ignores blanks around the term and an empty term', () async {
      expect(await found('  atacado '), ['silva']);
      expect(await found('   '), hasLength(3));
    });

    test('reads percent and underscore as plain characters', () async {
      expect(await found('%'), ['half']);
      expect(await found('_'), ['half']);
      expect(await found('0%_'), ['half']);
    });

    test('works together with the status filter', () async {
      expect(await found('silva', status: OrderStatus.sent), isEmpty);
      expect(await found('silva', status: OrderStatus.draft), ['silva']);
    });
  });

  test('counts only the orders still waiting for the network', () async {
    await insertLocal('synced', syncStatus: SyncStatus.synced);
    await insertLocal('pending-1', syncStatus: SyncStatus.pending);
    await insertLocal('pending-2', syncStatus: SyncStatus.pending);
    await insertLocal('conflict', syncStatus: SyncStatus.conflict);

    expect(await repository.watchPendingCount().first, 2);
  });

  test('the pending count drops when an order is synced', () async {
    await insertLocal('pending', syncStatus: SyncStatus.pending);
    final counts = repository.watchPendingCount().take(2).toList();
    await pumpEventQueue();

    await (db.update(db.orders))
        .write(const OrdersCompanion(syncStatus: Value(SyncStatus.synced)));

    expect(await counts, [1, 0]);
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

      await syncQueue.syncPending();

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

      await syncQueue.syncPending();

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

      await syncQueue.syncPending();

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
        when(() => api.get(any(), query: any(named: 'query')))
            .thenThrow(const NetworkException('offline'));
        when(() => api.post(any(), body: any(named: 'body'))).thenAnswer(
          (_) async => ApiResponse(statusCode: 201, data: serverDetail('s2')),
        );

        await syncQueue.syncPending();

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

      await syncQueue.syncPending();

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

      await syncQueue.syncPending();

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

      await syncQueue.syncPending();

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

        await syncQueue.syncPending();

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
      when(() => api.get(any(), query: any(named: 'query')))
          .thenThrow(const NetworkException('offline'));

      await syncQueue.syncPending();

      final order = (await db.select(db.orders).get()).single;
      expect(order.syncStatus, SyncStatus.conflict);
    });
  });

  test('local writes are stamped with the repository clock', () async {
    var clock = DateTime.utc(2026, 12, 4, 12);
    final timed = OrdersRepository(
      api: api,
      db: db,
      store: OrdersStore(db),
      now: () => clock,
    );
    const draft = OrderDraft(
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
    );
    Future<Order> order() async => (await db.select(db.orders).get()).single;

    final localId = await timed.createOrder(draft);
    expect((await order()).createdAt.toUtc(), clock);
    expect((await order()).updatedAt.toUtc(), clock);

    clock = DateTime.utc(2026, 12, 4, 13);
    await timed.updateOrder(localId, draft);
    expect((await order()).updatedAt.toUtc(), clock);

    clock = DateTime.utc(2026, 12, 4, 14);
    await timed.changeStatus(localId, OrderStatus.sent);
    expect((await order()).updatedAt.toUtc(), clock);
  });

  group('retrying', () {
    late DateTime clock;
    late OrdersRepository timed;
    late OrderSyncQueue timedQueue;

    const draft = OrderDraft(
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
    );

    ApiResponse created(String uuid) =>
        ApiResponse(statusCode: 201, data: _serverOrder(uuid));

    Future<QueuedOperation> onlyOperation() async =>
        (await db.select(db.syncQueue).get()).single;

    setUp(() {
      clock = DateTime.utc(2026, 12, 4, 12);
      final store = OrdersStore(db);
      timed = OrdersRepository(
        api: api,
        db: db,
        store: store,
        now: () => clock,
      );
      timedQueue = OrderSyncQueue(
        api: api,
        db: db,
        store: store,
        now: () => clock,
      );
    });

    test('a network failure waits 2 s, then 4 s', () async {
      await timed.createOrder(draft);
      when(() => api.post(any(), body: any(named: 'body')))
          .thenThrow(const NetworkException('offline'));
      when(() => api.get(any(), query: any(named: 'query')))
          .thenThrow(const NetworkException('offline'));

      await timedQueue.syncPending();
      var queued = await onlyOperation();
      expect(queued.attempts, 1);
      expect(
        queued.nextAttemptAt?.toUtc(),
        clock.add(const Duration(seconds: 2)),
      );

      clock = clock.add(const Duration(seconds: 2));
      await timedQueue.syncPending();
      queued = await onlyOperation();
      expect(queued.attempts, 2);
      expect(
        queued.nextAttemptAt?.toUtc(),
        clock.add(const Duration(seconds: 4)),
      );
    });

    test('nothing is sent before the wait is over', () async {
      await timed.createOrder(draft);
      when(() => api.post(any(), body: any(named: 'body')))
          .thenThrow(const ServerException('down', statusCode: 503));
      await timedQueue.syncPending();
      clearInteractions(api);

      clock = clock.add(const Duration(seconds: 1));
      await timedQueue.syncPending();

      verifyNever(() => api.post(any(), body: any(named: 'body')));
      expect(
        (await timedQueue.nextRetryAt())?.toUtc(),
        DateTime.utc(2026, 12, 4, 12, 0, 2),
      );
    });

    test('sends again once the wait is over', () async {
      await timed.createOrder(draft);
      when(() => api.post(any(), body: any(named: 'body')))
          .thenThrow(const NetworkException('offline'));
      await timedQueue.syncPending();
      serve(_page([]));
      when(() => api.post(any(), body: any(named: 'body')))
          .thenAnswer((_) async => created('s1'));

      clock = clock.add(const Duration(seconds: 2));
      await timedQueue.syncPending();

      expect(await db.select(db.syncQueue).get(), isEmpty);
      expect((await db.select(db.orders).get()).single.serverUuid, 's1');
    });

    test('a 429 waits as long as Retry-After says', () async {
      await timed.createOrder(draft);
      when(() => api.post(any(), body: any(named: 'body'))).thenThrow(
        const RateLimitedException(
          'Too many',
          retryAfter: Duration(seconds: 45),
        ),
      );

      await timedQueue.syncPending();

      final queued = await onlyOperation();
      expect(
        queued.nextAttemptAt?.toUtc(),
        clock.add(const Duration(seconds: 45)),
      );
      // The request was refused, so it cannot have created anything.
      expect(queued.sendingSince, isNull);
    });

    test('an order that is waiting does not hold back another', () async {
      final waiting = await timed.createOrder(draft);
      var calls = 0;
      when(() => api.post(any(), body: any(named: 'body')))
          .thenAnswer((_) async {
            if (++calls == 1) throw const NetworkException('offline');
            return created('s2');
          });
      await timedQueue.syncPending();
      final other = await timed.createOrder(draft);

      await timedQueue.syncPending();

      final orders = {
        for (final o in await db.select(db.orders).get()) o.localId: o,
      };
      expect(orders[other]!.syncStatus, SyncStatus.synced);
      expect(orders[waiting]!.syncStatus, SyncStatus.pending);
    });

    test(
      'the next operation of an order waits behind the one that failed',
      () async {
        await insertLocal(
          'local-1',
          serverUuid: 's1',
          syncStatus: SyncStatus.synced,
        );
        await timed.updateOrder('local-1', draft);
        await timed.changeStatus('local-1', OrderStatus.sent);
        when(() => api.put(any(), body: any(named: 'body')))
            .thenThrow(const NetworkException('offline'));
        await timedQueue.syncPending();

        clock = clock.add(const Duration(seconds: 1));
        await timedQueue.syncPending();

        verifyNever(() => api.patch(any(), body: any(named: 'body')));
        expect(await db.select(db.syncQueue).get(), hasLength(2));
      },
    );

    test('a conflicted order is left alone', () async {
      await insertLocal(
        'local-1',
        serverUuid: 's1',
        syncStatus: SyncStatus.synced,
      );
      await timed.updateOrder('local-1', draft);
      when(() => api.put(any(), body: any(named: 'body')))
          .thenThrow(const ConflictException('stale'));
      when(() => api.get(any(), query: any(named: 'query')))
          .thenThrow(const NetworkException('offline'));
      await timedQueue.syncPending();
      clearInteractions(api);

      await timedQueue.syncPending();

      verifyNever(() => api.put(any(), body: any(named: 'body')));
      expect(await timedQueue.nextRetryAt(), isNull);
    });

    test('a rejected order is sent again only after an edit', () async {
      final localId = await timed.createOrder(draft);
      when(() => api.post(any(), body: any(named: 'body')))
          .thenThrow(const ValidationException('Invalid item', {}));
      await timedQueue.syncPending();
      await timedQueue.syncPending();
      verify(() => api.post(any(), body: any(named: 'body'))).called(1);

      await timed.updateOrder(localId, draft);
      expect((await onlyOperation()).lastError, isNull);
      await timedQueue.syncPending();

      verify(() => api.post(any(), body: any(named: 'body'))).called(1);
    });

    test('coming back online makes waiting operations due', () async {
      await timed.createOrder(draft);
      when(() => api.post(any(), body: any(named: 'body')))
          .thenThrow(const NetworkException('offline'));
      await timedQueue.syncPending();
      expect(await timedQueue.nextRetryAt(), isNotNull);

      await timedQueue.clearBackoff();

      expect(await timedQueue.nextRetryAt(), isNull);
      expect((await onlyOperation()).nextAttemptAt, isNull);
    });

    test('an expired session leaves the queue as it was', () async {
      await timed.createOrder(draft);
      when(() => api.post(any(), body: any(named: 'body')))
          .thenThrow(const SessionExpiredException('expired'));

      await timedQueue.syncPending();

      final queued = await onlyOperation();
      expect(queued.attempts, 0);
      expect(queued.nextAttemptAt?.toUtc(), isNull);
      expect(queued.lastError, isNull);
    });
  });

  test('an order the server no longer has is marked as a conflict', () async {
    await insertLocal(
      'local-1',
      serverUuid: 's1',
      syncStatus: SyncStatus.synced,
    );
    await (db.update(db.orders))
        .write(const OrdersCompanion(version: Value(1)));
    await repository.changeStatus('local-1', OrderStatus.sent);
    when(() => api.patch(any(), body: any(named: 'body')))
        .thenThrow(const NotFoundException('gone'));

    await syncQueue.syncPending();

    final order = (await db.select(db.orders).get()).single;
    expect(order.syncStatus, SyncStatus.conflict);
    expect(order.serverSnapshot, isNull);
    expect(await db.select(db.syncQueue).get(), hasLength(1));
  });

  test('asking about a conflict on an unknown order fails loudly', () {
    expect(() => resolver.fetchConflict('nope'), throwsStateError);
  });

  group('resolving a conflict', () {
    const draft = OrderDraft(
      customerUuid: 'customer-1',
      customerName: 'Mercado Bom Preço Ltda',
      notes: 'Mine',
      items: [
        DraftItem(
          productUuid: 'product-1',
          productName: 'Coffee',
          unitPrice: Money.fromCents(1890),
          quantity: 5,
        ),
      ],
    );

    Json onServer({String status = 'draft', int version = 2}) => {
      ..._serverOrder('s1', status: status, total: '56.70', version: version),
      'notes': 'Theirs',
      'items': [
        {
          'product_uuid': 'product-1',
          'product_name': 'Coffee',
          'quantity': 3,
          'unit_price': '18.90',
          'total': '56.70',
          'position': 1,
        },
      ],
    };

    void serverReturns(Json order) =>
        when(() => api.get('/orders/s1'))
            .thenAnswer((_) async => ApiResponse(statusCode: 200, data: order));

    Future<Order> only() async => (await db.select(db.orders).get()).single;

    Future<void> syncedOrder({OrderStatus status = OrderStatus.draft}) async {
      await insertLocal(
        'local-1',
        serverUuid: 's1',
        syncStatus: SyncStatus.synced,
      );
      await (db.update(
        db.orders,
      )).write(OrdersCompanion(version: const Value(1), status: Value(status)));
    }

    /// An edit that the server refuses because its copy moved on.
    Future<void> staleEdit(Json server) async {
      await syncedOrder();
      await repository.updateOrder('local-1', draft);
      when(() => api.put(any(), body: any(named: 'body')))
          .thenThrow(const ConflictException('stale'));
      serverReturns(server);
      await syncQueue.syncPending();
    }

    test('a 409 marks the order and keeps the server copy', () async {
      await staleEdit(onServer());

      final order = await only();
      expect(order.syncStatus, SyncStatus.conflict);
      expect(order.serverSnapshot, contains('"version":2'));
      expect(await db.select(db.syncQueue).get(), hasLength(1));
    });

    test('a newer draft on the server offers both choices', () async {
      await staleEdit(onServer());

      final conflict = await resolver.fetchConflict('local-1');

      expect(conflict.canKeepMine, isTrue);
      expect(conflict.server?.notes, 'Theirs');
      expect(conflict.server?.items.single.quantity, 3);
    });

    test(
      'a server order that is no longer a draft offers only its own',
      () async {
        await staleEdit(onServer(status: 'sent'));

        final conflict = await resolver.fetchConflict('local-1');

        expect(conflict.canKeepMine, isFalse);
        expect(conflict.server?.status, OrderStatus.sent);
      },
    );

    group('a status change that already reached the server', () {
      Future<void> queueSent() async {
        await syncedOrder();
        await repository.changeStatus('local-1', OrderStatus.sent);
      }

      test('is taken as done when the retry gets a 409', () async {
        await queueSent();
        when(() => api.patch(any(), body: any(named: 'body')))
            .thenThrow(const ConflictException('stale'));
        serverReturns(onServer(status: 'sent'));

        await syncQueue.syncPending();

        final order = await only();
        expect(order.syncStatus, SyncStatus.synced);
        expect(order.status, OrderStatus.sent);
        expect(order.version, 2);
        expect(order.serverSnapshot, isNull);
        expect(await db.select(db.syncQueue).get(), isEmpty);
      });

      test(
        'lets the next change of the order go out on the new version',
        () async {
          await queueSent();
          await repository.changeStatus('local-1', OrderStatus.invoiced);
          var patches = 0;
          when(() => api.patch(any(), body: any(named: 'body')))
              .thenAnswer((_) async {
                if (patches++ == 0) throw const ConflictException('stale');
                return ApiResponse(
                  statusCode: 200,
                  data: onServer(status: 'invoiced', version: 3),
                );
              });
          serverReturns(onServer(status: 'sent'));

          await syncQueue.syncPending();

          verify(
            () => api.patch(
              '/orders/s1/status',
              body: {'status': 'invoiced', 'version': 2},
            ),
          ).called(1);
          final order = await only();
          expect(order.syncStatus, SyncStatus.synced);
          expect(order.status, OrderStatus.invoiced);
          expect(await db.select(db.syncQueue).get(), isEmpty);
        },
      );

      test('stays a conflict when the server has another status', () async {
        await queueSent();
        when(() => api.patch(any(), body: any(named: 'body')))
            .thenThrow(const ConflictException('stale'));
        serverReturns(onServer(status: 'invoiced'));

        await syncQueue.syncPending();

        expect((await only()).syncStatus, SyncStatus.conflict);
        expect(await db.select(db.syncQueue).get(), hasLength(1));
      });

      test('stays a conflict when the server cannot be asked', () async {
        await queueSent();
        when(() => api.patch(any(), body: any(named: 'body')))
            .thenThrow(const ConflictException('stale'));
        when(() => api.get('/orders/s1'))
            .thenThrow(const NetworkException('offline'));

        await syncQueue.syncPending();

        expect((await only()).syncStatus, SyncStatus.conflict);
        expect(await db.select(db.syncQueue).get(), hasLength(1));
      });
    });

    test(
      'a status change can be kept while the server is where it starts',
      () async {
        await syncedOrder();
        await repository.changeStatus('local-1', OrderStatus.sent);
        when(() => api.patch(any(), body: any(named: 'body')))
            .thenThrow(const ConflictException('stale'));
        serverReturns(onServer());
        await syncQueue.syncPending();

        expect((await resolver.fetchConflict('local-1')).canKeepMine, isTrue);
      },
    );

    test('a refused invoice offers only the server version', () async {
      await syncedOrder(status: OrderStatus.sent);
      await repository.changeStatus('local-1', OrderStatus.invoiced);
      when(() => api.patch(any(), body: any(named: 'body')))
          .thenThrow(const ForbiddenException('Admins only'));
      serverReturns(onServer(status: 'sent', version: 1));
      await syncQueue.syncPending();

      final conflict = await resolver.fetchConflict('local-1');

      expect(conflict.canKeepMine, isFalse);
      expect(conflict.serverDeleted, isFalse);
    });

    test(
      'an order deleted on the server has nothing to compare with',
      () async {
        await staleEdit(onServer());
        when(() => api.get('/orders/s1'))
            .thenThrow(const NotFoundException('gone'));

        final conflict = await resolver.fetchConflict('local-1');

        expect(conflict.serverDeleted, isTrue);
        expect(conflict.canKeepMine, isFalse);
        expect((await only()).serverSnapshot, isNull);
      },
    );

    test('offline it compares with the copy kept at the conflict', () async {
      await staleEdit(onServer());
      when(() => api.get('/orders/s1'))
          .thenThrow(const NetworkException('offline'));

      final conflict = await resolver.fetchConflict('local-1');

      expect(conflict.server?.notes, 'Theirs');
      expect(conflict.canKeepMine, isTrue);
    });

    test('offline without a kept copy it reports the network error', () async {
      await staleEdit(onServer());
      await (db.update(db.orders))
          .write(const OrdersCompanion(serverSnapshot: Value(null)));
      when(() => api.get('/orders/s1'))
          .thenThrow(const NetworkException('offline'));

      expect(
        () => resolver.fetchConflict('local-1'),
        throwsA(isA<NetworkException>()),
      );
    });

    test(
      'keeping mine sends the change again with the server version',
      () async {
        await staleEdit(onServer(version: 4));
        when(() => api.put(any(), body: any(named: 'body'))).thenAnswer(
          (_) async => ApiResponse(statusCode: 200, data: onServer(version: 5)),
        );

        await resolver.keepMine('local-1');
        expect((await only()).syncStatus, SyncStatus.pending);
        await syncQueue.syncPending();

        final body =
            verify(() => api.put('/orders/s1', body: captureAny(named: 'body')))
                    .captured
                    .last
                as Json;
        expect(body['version'], 4);
        expect(body['notes'], 'Mine');
        final order = await only();
        expect(order.syncStatus, SyncStatus.synced);
        expect(order.version, 5);
        expect(await db.select(db.syncQueue).get(), isEmpty);
      },
    );

    test(
      'keeping mine is refused when the server cannot take the change',
      () async {
        await staleEdit(onServer(status: 'sent'));

        expect(() => resolver.keepMine('local-1'), throwsStateError);
        expect((await only()).syncStatus, SyncStatus.conflict);
      },
    );

    test(
      'using the server version replaces the order and empties the queue',
      () async {
        await staleEdit(onServer());

        await resolver.useServer('local-1');

        final order = await only();
        expect(order.syncStatus, SyncStatus.synced);
        expect(order.notes, 'Theirs');
        expect(order.version, 2);
        expect(order.serverSnapshot, isNull);
        expect(await db.select(db.syncQueue).get(), isEmpty);
        final items = await db.select(db.orderItems).get();
        expect(items.single.quantity, 3);
      },
    );

    test('discarding removes an order the server no longer has', () async {
      await staleEdit(onServer());

      await resolver.discard('local-1');

      expect(await db.select(db.orders).get(), isEmpty);
      expect(await db.select(db.orderItems).get(), isEmpty);
      expect(await db.select(db.syncQueue).get(), isEmpty);
    });

    test('only a conflicted order can be resolved', () async {
      await syncedOrder();

      expect(() => resolver.useServer('local-1'), throwsStateError);
      expect(() => resolver.discard('local-1'), throwsStateError);
    });
  });

  group('a create that may have reached the server', () {
    late DateTime clock;
    late OrdersRepository timed;
    late OrderSyncQueue timedQueue;

    const draft = OrderDraft(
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
    );

    Json onServer(
      String uuid, {
      DateTime? createdAt,
      String? notes,
      int quantity = 2,
    }) => {
      ..._serverOrder(
        uuid,
        total: '37.80',
        createdAt: (createdAt ?? clock).toIso8601String(),
      ),
      'notes': notes,
      'items': [
        {
          'product_uuid': 'product-1',
          'product_name': 'Coffee',
          'quantity': quantity,
          'unit_price': '18.90',
          'total': '37.80',
          'position': 1,
        },
      ],
    };

    /// The first send went out and the answer never came back.
    Future<void> unanswered([OrderDraft order = draft]) async {
      await timed.createOrder(order);
      when(() => api.post(any(), body: any(named: 'body')))
          .thenThrow(const NetworkException('offline'));
      await timedQueue.syncPending();
      clearInteractions(api);
      clock = clock.add(const Duration(minutes: 1));
    }

    void serverHas(List<Json> orders) {
      serve(_page(orders));
      for (final order in orders) {
        when(() => api.get('/orders/${order['uuid']}'))
            .thenAnswer((_) async => ApiResponse(statusCode: 200, data: order));
      }
    }

    void postWorks() => when(() => api.post(any(), body: any(named: 'body')))
        .thenAnswer(
          (_) async => ApiResponse(statusCode: 201, data: onServer('new')),
        );

    setUp(() {
      clock = DateTime.utc(2026, 12, 4, 12);
      final store = OrdersStore(db);
      timed = OrdersRepository(
        api: api,
        db: db,
        store: store,
        now: () => clock,
      );
      timedQueue = OrderSyncQueue(
        api: api,
        db: db,
        store: store,
        now: () => clock,
      );
    });

    test('is adopted instead of sent again', () async {
      await unanswered();
      serverHas([onServer('s1')]);
      postWorks();

      await timedQueue.syncPending();

      verifyNever(() => api.post(any(), body: any(named: 'body')));
      final order = (await db.select(db.orders).get()).single;
      expect(order.serverUuid, 's1');
      expect(order.syncStatus, SyncStatus.synced);
      expect(await db.select(db.syncQueue).get(), isEmpty);
    });

    test('looks only at that customer', () async {
      await unanswered();
      serverHas([]);
      postWorks();

      await timedQueue.syncPending();

      verify(
        () => api.get(
          '/orders',
          query: any(
            named: 'query',
            that: containsPair('customer_uuid', 'customer-1'),
          ),
        ),
      ).called(1);
    });

    test('is sent when the server has no such order', () async {
      await unanswered();
      serverHas([]);
      postWorks();

      await timedQueue.syncPending();

      verify(() => api.post(any(), body: any(named: 'body'))).called(1);
      expect((await db.select(db.orders).get()).single.serverUuid, 'new');
    });

    test('is sent when the match has other items', () async {
      await unanswered();
      serverHas([onServer('s1', quantity: 5)]);
      postWorks();

      await timedQueue.syncPending();

      verify(() => api.post(any(), body: any(named: 'body'))).called(1);
    });

    test('is sent when the match has other notes', () async {
      await unanswered();
      serverHas([onServer('s1', notes: 'Early')]);
      postWorks();

      await timedQueue.syncPending();

      verify(() => api.post(any(), body: any(named: 'body'))).called(1);
    });

    test('is sent when the match is older than the local order', () async {
      await unanswered();
      serverHas([
        onServer('s1', createdAt: clock.subtract(const Duration(days: 1))),
      ]);
      postWorks();

      await timedQueue.syncPending();

      verify(() => api.post(any(), body: any(named: 'body'))).called(1);
    });

    test(
      'does not take an order that belongs to another local order',
      () async {
        await insertLocal(
          'other',
          serverUuid: 's1',
          syncStatus: SyncStatus.synced,
        );
        await unanswered();
        serverHas([onServer('s1')]);
        postWorks();

        await timedQueue.syncPending();

        verify(() => api.post(any(), body: any(named: 'body'))).called(1);
      },
    );

    test('keeps looking on the next page of the customer orders', () async {
      await unanswered();
      when(() => api.get('/orders', query: any(named: 'query')))
          .thenAnswer((invocation) async {
            final page = (invocation.namedArguments[#query]! as Map)['page'];
            return page == 1
                ? _page([onServer('other', quantity: 9)], last: 2)
                : _page([onServer('s1')], page: 2, last: 2);
          });
      when(() => api.get('/orders/other')).thenAnswer(
        (_) async =>
            ApiResponse(statusCode: 200, data: onServer('other', quantity: 9)),
      );
      when(() => api.get('/orders/s1')).thenAnswer(
        (_) async => ApiResponse(statusCode: 200, data: onServer('s1')),
      );
      postWorks();

      await timedQueue.syncPending();

      verifyNever(() => api.post(any(), body: any(named: 'body')));
      expect((await db.select(db.orders).get()).single.serverUuid, 's1');
    });

    test(
      'is sent when the match was deleted before it could be read',
      () async {
        await unanswered();
        serve(_page([onServer('s1')]));
        when(() => api.get('/orders/s1'))
            .thenThrow(const NotFoundException('gone'));
        postWorks();

        await timedQueue.syncPending();

        verify(() => api.post(any(), body: any(named: 'body'))).called(1);
      },
    );

    test('is not sent while the lookup fails', () async {
      await unanswered();
      when(() => api.get(any(), query: any(named: 'query')))
          .thenThrow(const NetworkException('offline'));
      postWorks();

      await timedQueue.syncPending();

      verifyNever(() => api.post(any(), body: any(named: 'body')));
      final queued = (await db.select(db.syncQueue).get()).single;
      expect(queued.sendingSince, isNotNull);
      expect(queued.attempts, 2);
    });

    test('keeps the doubt when the lookup itself is rate limited', () async {
      await unanswered();
      when(() => api.get(any(), query: any(named: 'query'))).thenThrow(
        const RateLimitedException(
          'Too many',
          retryAfter: Duration(seconds: 9),
        ),
      );

      await timedQueue.syncPending();

      final queued = (await db.select(db.syncQueue).get()).single;
      expect(queued.sendingSince, isNotNull);
    });

    test('is not looked up when it was never sent', () async {
      await timed.createOrder(draft);
      postWorks();

      await timedQueue.syncPending();

      verifyNever(() => api.get(any(), query: any(named: 'query')));
    });

    test('an edit goes out as an update behind it', () async {
      await unanswered();
      final localId = (await db.select(db.orders).get()).single.localId;

      await timed.updateOrder(
        localId,
        const OrderDraft(
          customerUuid: 'customer-1',
          customerName: 'Mercado Bom Preço Ltda',
          items: [
            DraftItem(
              productUuid: 'product-1',
              productName: 'Coffee',
              unitPrice: Money.fromCents(1890),
              quantity: 5,
            ),
          ],
        ),
      );

      final queue = await (db.select(
        db.syncQueue,
      )..orderBy([(q) => OrderingTerm.asc(q.id)])).get();
      expect(
        [for (final q in queue) q.operation],
        [SyncOperation.create, SyncOperation.update],
      );
      expect(queue.first.payload, contains('"quantity":2'));
      expect(queue.last.payload, contains('"quantity":5'));
    });

    test('is still found after the order was edited', () async {
      await unanswered();
      final localId = (await db.select(db.orders).get()).single.localId;
      await timed.updateOrder(
        localId,
        const OrderDraft(
          customerUuid: 'customer-1',
          customerName: 'Mercado Bom Preço Ltda',
          items: [
            DraftItem(
              productUuid: 'product-1',
              productName: 'Coffee',
              unitPrice: Money.fromCents(1890),
              quantity: 5,
            ),
          ],
        ),
      );
      serverHas([onServer('s1')]);
      when(() => api.put(any(), body: any(named: 'body'))).thenAnswer(
        (_) async =>
            ApiResponse(statusCode: 200, data: onServer('s1', quantity: 5)),
      );

      await timedQueue.syncPending();

      verifyNever(() => api.post(any(), body: any(named: 'body')));
      verify(() => api.put('/orders/s1', body: any(named: 'body'))).called(1);
      expect(await db.select(db.syncQueue).get(), isEmpty);
    });
  });
}
