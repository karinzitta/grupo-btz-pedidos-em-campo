import 'dart:async';

import 'package:field_orders/core/database/app_database.dart';
import 'package:field_orders/core/database/enums.dart';
import 'package:field_orders/core/money.dart';
import 'package:field_orders/core/network/api_exception.dart';
import 'package:field_orders/core/sync/sync_engine.dart';
import 'package:field_orders/features/orders/data/orders_repository.dart';
import 'package:field_orders/features/orders/data/sync_engine_provider.dart';
import 'package:field_orders/features/orders/presentation/orders_list_notifier.dart';
import 'package:field_orders/features/orders/presentation/orders_search_notifier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockOrdersRepository extends Mock implements OrdersRepository {}

class _MockSyncEngine extends Mock implements SyncEngine {}

Order _order(String id) {
  final now = DateTime.utc(2026, 12, 4, 10);
  return Order(
    localId: id,
    serverUuid: id,
    customerUuid: 'customer-1',
    customerName: 'Mercado Bom Preço Ltda',
    status: OrderStatus.draft,
    total: Money.parse('18.90'),
    version: 1,
    syncStatus: SyncStatus.synced,
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  late _MockOrdersRepository repository;
  final engine = _MockSyncEngine();
  late StreamController<List<Order>> database;
  late ProviderContainer container;

  setUp(() {
    when(() => engine.sync()).thenAnswer((_) async {});
    repository = _MockOrdersRepository();
    database = StreamController<List<Order>>.broadcast();
    when(
      () => repository.watchOrders(
        status: any(named: 'status'),
        search: any(named: 'search'),
      ),
    ).thenAnswer((_) => database.stream);
    container = ProviderContainer(
      overrides: [
        ordersRepositoryProvider.overrideWithValue(repository),
        syncEngineProvider.overrideWithValue(engine),
      ],
    );
    addTearDown(() {
      container.dispose();
      database.close();
    });
  });

  void fetchReturns({required bool hasMore}) {
    when(() => repository.fetchPage(any(), status: any(named: 'status')))
        .thenAnswer((_) async => hasMore);
  }

  OrdersListState read() => container.read(ordersListProvider(null));

  /// Keeps the provider alive and lets its first fetch and stream events run.
  Future<void> open() async {
    container.listen(ordersListProvider(null), (_, _) {});
    await pumpEventQueue();
  }

  test('is loading until the database answers', () async {
    fetchReturns(hasMore: false);

    expect(read().isLoading, isTrue);
    await open();
    expect(read().isLoading, isTrue);

    database.add([_order('a')]);
    await pumpEventQueue();

    expect(read().isLoading, isFalse);
    expect(read().orders, hasLength(1));
  });

  test(
    'shows the saved orders even when the server cannot be reached',
    () async {
      when(() => repository.fetchPage(any(), status: any(named: 'status')))
          .thenThrow(const NetworkException('offline'));
      await open();

      database.add([_order('a')]);
      await pumpEventQueue();

      expect(read().orders, hasLength(1));
      expect(read().hasFailed, isFalse);
      expect(read().error, isA<NetworkException>());
    },
  );

  test('is empty when there is nothing locally or on the server', () async {
    fetchReturns(hasMore: false);
    await open();

    database.add([]);
    await pumpEventQueue();

    expect(read().isEmpty, isTrue);
    expect(read().hasFailed, isFalse);
  });

  test('fails when there is nothing locally and the server errors', () async {
    when(() => repository.fetchPage(any(), status: any(named: 'status')))
        .thenThrow(const ServerException('boom', statusCode: 500));
    await open();

    database.add([]);
    await pumpEventQueue();

    expect(read().hasFailed, isTrue);
    expect(read().isEmpty, isFalse);
  });

  test('loads the next pages until the server has no more', () async {
    var served = 0;
    when(() => repository.fetchPage(any(), status: any(named: 'status')))
        .thenAnswer((_) async => ++served < 3);
    await open();
    final notifier = container.read(ordersListProvider(null).notifier);

    await notifier.loadMore();
    await notifier.loadMore();
    await notifier.loadMore();
    await notifier.loadMore();

    verify(() => repository.fetchPage(1, status: null)).called(1);
    verify(() => repository.fetchPage(2, status: null)).called(1);
    verify(() => repository.fetchPage(3, status: null)).called(1);
    verifyNever(() => repository.fetchPage(4, status: null));
    expect(read().hasMore, isFalse);
  });

  test('stays quiet after a failed page until retried', () async {
    when(() => repository.fetchPage(1, status: any(named: 'status')))
        .thenAnswer((_) async => true);
    when(() => repository.fetchPage(2, status: any(named: 'status')))
        .thenThrow(const NetworkException('offline'));
    await open();
    final notifier = container.read(ordersListProvider(null).notifier);

    await notifier.loadMore();
    await notifier.loadMore();
    verify(() => repository.fetchPage(2, status: null)).called(1);

    await notifier.retry();
    verify(() => repository.fetchPage(2, status: null)).called(1);
  });

  test('refreshing starts again from the first page', () async {
    fetchReturns(hasMore: true);
    await open();
    final notifier = container.read(ordersListProvider(null).notifier);
    await notifier.loadMore();

    await notifier.refresh();

    verify(() => repository.fetchPage(1, status: null)).called(2);
  });

  test('passes the status filter to the repository', () async {
    fetchReturns(hasMore: false);
    container.listen(ordersListProvider(OrderStatus.sent), (_, _) {});
    await pumpEventQueue();

    verify(() => repository.watchOrders(status: OrderStatus.sent, search: ''))
        .called(1);
    verify(() => repository.fetchPage(1, status: OrderStatus.sent)).called(1);
  });

  test('searching watches the database again without syncing again', () async {
    fetchReturns(hasMore: false);
    await open();
    clearInteractions(engine);

    container.read(ordersSearchProvider.notifier).update('bom');
    await pumpEventQueue();

    verify(() => repository.watchOrders(status: null, search: 'bom')).called(1);
    verify(() => repository.fetchPage(1, status: null)).called(1);
    verifyNever(() => engine.sync());
  });

  test('a status filter opened after typing keeps the search', () async {
    fetchReturns(hasMore: false);
    await open();
    container.read(ordersSearchProvider.notifier).update('bom');

    container.listen(ordersListProvider(OrderStatus.sent), (_, _) {});
    await pumpEventQueue();

    verify(
      () => repository.watchOrders(status: OrderStatus.sent, search: 'bom'),
    ).called(1);
  });
}
