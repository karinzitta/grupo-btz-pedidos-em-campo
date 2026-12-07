import '../../support/localized_app.dart';

import 'dart:async';

import 'package:field_orders/core/database/app_database.dart';
import 'package:field_orders/core/database/enums.dart';
import 'package:field_orders/core/money.dart';
import 'package:field_orders/core/network/api_exception.dart';
import 'package:field_orders/core/sync/sync_engine.dart';
import 'package:field_orders/features/orders/data/orders_repository.dart';
import 'package:field_orders/features/orders/data/sync_engine_provider.dart';
import 'package:field_orders/features/orders/presentation/orders_screen.dart';
import 'package:field_orders/features/orders/presentation/orders_skeleton.dart';
import 'package:field_orders/features/orders/presentation/sync_banner.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

class _MockOrdersRepository extends Mock implements OrdersRepository {}

class _MockSyncEngine extends Mock implements SyncEngine {}

Order _order(
  String name, {
  OrderStatus status = OrderStatus.draft,
  SyncStatus syncStatus = SyncStatus.synced,
  DateTime? createdAt,
}) {
  final created = createdAt ?? DateTime(2026, 12, 4, 15);
  return Order(
    localId: name,
    serverUuid: name,
    customerUuid: 'customer-1',
    customerName: name,
    status: status,
    total: Money.parse('18.90'),
    version: 1,
    syncStatus: syncStatus,
    createdAt: created,
    updatedAt: created,
  );
}

void main() {
  late _MockOrdersRepository repository;
  final engine = _MockSyncEngine();

  setUp(() {
    when(() => engine.sync()).thenAnswer((_) async {});
    repository = _MockOrdersRepository();
    when(() => repository.fetchPage(any(), status: any(named: 'status')))
        .thenAnswer((_) async => false);
  });

  Future<void> show(
    WidgetTester tester,
    List<Order> saved, {
    bool connected = true,
    int pending = 0,
  }) async {
    when(
      () => repository.watchOrders(
        status: any(named: 'status'),
        search: any(named: 'search'),
      ),
    ).thenAnswer((_) => Stream.value(saved));
    when(() => repository.watchPendingCount())
        .thenAnswer((_) => Stream.value(pending));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ordersRepositoryProvider.overrideWithValue(repository),
          syncEngineProvider.overrideWithValue(engine),
          connectedProvider.overrideWith((ref) => Stream.value(connected)),
        ],
        child: localizedApp(home: const OrdersScreen()),
      ),
    );
  }

  testWidgets('shows placeholders until the first fetch finishes', (
    tester,
  ) async {
    final fetch = Completer<bool>();
    when(() => repository.fetchPage(any(), status: any(named: 'status')))
        .thenAnswer((_) => fetch.future);

    await show(tester, []);
    await tester.pump();

    expect(find.byType(OrdersSkeleton), findsOneWidget);
    expect(find.bySemanticsLabel('Loading orders'), findsOneWidget);

    fetch.complete(false);
    await tester.pumpAndSettle();
    expect(find.text('No orders yet.'), findsOneWidget);
  });

  testWidgets('lists the saved orders', (tester) async {
    await show(tester, [_order('Mercado Bom Preço Ltda')]);
    await tester.pumpAndSettle();

    expect(find.text('Mercado Bom Preço Ltda'), findsOneWidget);
    expect(find.text('DEC 4, 2026'), findsOneWidget);
    expect(find.text('15:00'), findsOneWidget);
    expect(
      find.descendant(of: find.byType(Card), matching: find.text('Draft')),
      findsOneWidget,
    );
    expect(find.text('R\$ 18.90'), findsOneWidget);
  });

  testWidgets('groups the orders under a label for their day', (tester) async {
    final now = DateTime.now();
    await show(tester, [
      _order('Today Ltda', createdAt: now),
      _order('Also today Ltda', createdAt: now),
      _order(
        'Yesterday Ltda',
        createdAt: now.subtract(const Duration(days: 1)),
      ),
    ]);
    await tester.pumpAndSettle();

    expect(find.text('TODAY'), findsOneWidget);
    expect(find.text('YESTERDAY'), findsOneWidget);
  });

  testWidgets('offers a retry when nothing is saved and the fetch fails', (
    tester,
  ) async {
    when(() => repository.fetchPage(any(), status: any(named: 'status')))
        .thenThrow(const ServerException('boom', statusCode: 500));

    await show(tester, []);
    await tester.pumpAndSettle();

    expect(find.text('boom'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('choosing a status filters the list', (tester) async {
    await show(tester, [_order('Mercado Bom Preço Ltda')]);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Sent'));
    await tester.pumpAndSettle();

    verify(() => repository.watchOrders(status: OrderStatus.sent, search: ''))
        .called(1);
    verify(() => repository.fetchPage(1, status: OrderStatus.sent)).called(1);
  });

  group('search', () {
    void matching(String term, List<Order> orders) {
      when(
        () => repository.watchOrders(
          status: any(named: 'status'),
          search: term,
        ),
      ).thenAnswer((_) => Stream.value(orders));
    }

    testWidgets('typing narrows the list to that customer', (tester) async {
      await show(tester, [_order('Atacado Silva'), _order('Mercado Bom')]);
      await tester.pumpAndSettle();
      matching('silva', [_order('Atacado Silva')]);

      await tester.enterText(find.byType(TextField), 'silva');
      await tester.pumpAndSettle();

      expect(find.text('Atacado Silva'), findsOneWidget);
      expect(find.text('Mercado Bom'), findsNothing);
    });

    testWidgets('says so when nobody matches', (tester) async {
      await show(tester, [_order('Atacado Silva')]);
      await tester.pumpAndSettle();
      matching('zzz', []);

      await tester.enterText(find.byType(TextField), 'zzz');
      await tester.pumpAndSettle();

      expect(
        find.text('No orders match “zzz” on this device.'),
        findsOneWidget,
      );
    });

    testWidgets('clearing brings the whole list back', (tester) async {
      await show(tester, [_order('Atacado Silva'), _order('Mercado Bom')]);
      await tester.pumpAndSettle();
      matching('silva', [_order('Atacado Silva')]);
      await tester.enterText(find.byType(TextField), 'silva');
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Clear search'));
      await tester.pumpAndSettle();

      expect(find.text('Mercado Bom'), findsOneWidget);
      expect(find.byTooltip('Clear search'), findsNothing);
    });
  });

  testWidgets('each order says whether it is synced, pending or in conflict', (
    tester,
  ) async {
    await show(tester, [
      _order('Synced Ltda'),
      _order('Pending Ltda', syncStatus: SyncStatus.pending),
      _order('Conflict Ltda', syncStatus: SyncStatus.conflict),
    ]);
    await tester.pumpAndSettle();

    for (final (name, label) in [
      ('Synced Ltda', 'Synced'),
      ('Pending Ltda', 'Pending'),
      ('Conflict Ltda', 'Conflict'),
    ]) {
      final card = find.ancestor(
        of: find.text(name),
        matching: find.byType(Card),
      );
      expect(
        find.descendant(of: card, matching: find.text(label)),
        findsOneWidget,
      );
    }
  });

  testWidgets('says nothing when online with nothing to send', (tester) async {
    await show(tester, [_order('Mercado Bom Preço Ltda')]);
    await tester.pumpAndSettle();

    expect(find.byType(SyncBanner), findsOneWidget);
    expect(find.textContaining('offline'), findsNothing);
    expect(find.textContaining('waiting to sync'), findsNothing);
  });

  testWidgets('warns about being offline', (tester) async {
    await show(tester, [_order('Mercado Bom Preço Ltda')], connected: false);
    await tester.pumpAndSettle();

    expect(find.text('You are offline'), findsOneWidget);
    expect(find.text('Changes are saved on this device.'), findsOneWidget);
  });

  testWidgets('counts the orders waiting to sync while online', (tester) async {
    await show(tester, [_order('Mercado Bom Preço Ltda')], pending: 3);
    await tester.pumpAndSettle();

    expect(find.text('3 orders waiting to sync'), findsOneWidget);
  });

  testWidgets('counts them too while offline, in the singular for one', (
    tester,
  ) async {
    await show(
      tester,
      [_order('Mercado Bom Preço Ltda')],
      connected: false,
      pending: 1,
    );
    await tester.pumpAndSettle();

    expect(find.text('You are offline'), findsOneWidget);
    expect(
      find.text('1 order will sync when you are back online.'),
      findsOneWidget,
    );
  });
}
