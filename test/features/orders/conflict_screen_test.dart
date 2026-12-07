import '../../support/localized_app.dart';

import 'package:field_orders/core/database/app_database.dart';
import 'package:field_orders/core/database/enums.dart';
import 'package:field_orders/core/money.dart';
import 'package:field_orders/core/network/api_exception.dart';
import 'package:field_orders/core/sync/sync_engine.dart';
import 'package:field_orders/features/orders/data/conflict_resolver.dart';
import 'package:field_orders/features/orders/data/orders_repository.dart';
import 'package:field_orders/features/orders/data/sync_engine_provider.dart';
import 'package:field_orders/features/orders/domain/order_conflict.dart';
import 'package:field_orders/features/orders/domain/order_snapshot.dart';
import 'package:field_orders/features/orders/presentation/conflict_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

class _MockOrdersRepository extends Mock implements OrdersRepository {}

class _MockConflictResolver extends Mock implements ConflictResolver {}

class _MockSyncEngine extends Mock implements SyncEngine {}

OrderDetail _mine() {
  final now = DateTime.utc(2026, 12, 4, 10);
  return OrderDetail(
    order: Order(
      localId: 'order-1',
      serverUuid: 'order-1',
      customerUuid: 'customer-1',
      customerName: 'Mercado Bom Preço Ltda',
      notes: 'Mine',
      status: OrderStatus.draft,
      total: Money.parse('94.50'),
      version: 1,
      syncStatus: SyncStatus.conflict,
      createdAt: now,
      updatedAt: now,
    ),
    items: [
      OrderItem(
        id: 1,
        orderLocalId: 'order-1',
        productUuid: 'product-1',
        productName: 'Coffee',
        quantity: 5,
        unitPrice: Money.parse('18.90'),
        total: Money.parse('94.50'),
        position: 1,
      ),
    ],
  );
}

OrderConflict _conflict({
  OrderStatus status = OrderStatus.draft,
  bool canKeepMine = true,
}) => OrderConflict(
  canKeepMine: canKeepMine,
  server: OrderSnapshot(
    customerName: 'Mercado Bom Preço Ltda',
    status: status,
    notes: 'Theirs',
    total: Money.parse('56.70'),
    items: [
      SnapshotItem(
        name: 'Coffee',
        quantity: 3,
        unitPrice: Money.parse('18.90'),
      ),
    ],
  ),
);

void main() {
  late _MockOrdersRepository repository;
  late _MockConflictResolver resolver;
  late _MockSyncEngine engine;

  setUp(() {
    repository = _MockOrdersRepository();
    resolver = _MockConflictResolver();
    when(() => repository.watchOrder('order-1'))
        .thenAnswer((_) => Stream.value(_mine()));
    engine = _MockSyncEngine();
    when(() => engine.sync()).thenAnswer((_) async {});
  });

  Future<void> show(WidgetTester tester) async {
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, _) => Scaffold(
            body: TextButton(
              onPressed: () => context.push('/conflict'),
              child: const Text('open'),
            ),
          ),
        ),
        GoRoute(
          path: '/conflict',
          builder: (_, _) => const ConflictScreen(localId: 'order-1'),
        ),
        GoRoute(
          path: '/orders',
          builder: (_, _) => const Scaffold(body: Text('orders list')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ordersRepositoryProvider.overrideWithValue(repository),
          conflictResolverProvider.overrideWithValue(resolver),
          syncEngineProvider.overrideWithValue(engine),
        ],
        child: localizedApp(router: router),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  void serverIs(OrderConflict conflict) =>
      when(() => resolver.fetchConflict('order-1'))
          .thenAnswer((_) async => conflict);

  testWidgets('puts the two versions side by side and flags what differs', (
    tester,
  ) async {
    serverIs(_conflict());
    await show(tester);

    expect(find.text('Your version'), findsOneWidget);
    expect(find.text('Server version'), findsOneWidget);
    expect(find.text('Mine'), findsOneWidget);
    expect(find.text('Theirs'), findsOneWidget);
    expect(find.text('Notes · differs'), findsOneWidget);
    expect(find.text('Items · differs'), findsOneWidget);
    expect(find.text('Total · differs'), findsOneWidget);
    expect(find.text('Customer'), findsOneWidget);
    expect(find.text('Status'), findsOneWidget);
  });

  testWidgets('offers both choices when the change can be sent again', (
    tester,
  ) async {
    serverIs(_conflict());
    await show(tester);

    expect(find.text('Keep mine'), findsOneWidget);
    expect(find.text('Use the server version'), findsOneWidget);
  });

  testWidgets('the choices span the width of the screen', (tester) async {
    serverIs(_conflict());
    await show(tester);

    final screen = tester.getSize(find.byType(Scaffold).last).width;
    for (final button in [
      find.widgetWithText(FilledButton, 'Keep mine'),
      find.widgetWithText(OutlinedButton, 'Use the server version'),
    ]) {
      expect(tester.getSize(button).width, screen - 40);
    }
  });

  testWidgets('offers only the server version once the order moved on', (
    tester,
  ) async {
    serverIs(_conflict(status: OrderStatus.sent, canKeepMine: false));
    await show(tester);

    expect(find.text('Keep mine'), findsNothing);
    expect(find.text('Use the server version'), findsOneWidget);
    expect(find.textContaining('sent there'), findsOneWidget);
  });

  testWidgets('keeping mine queues the change again and syncs', (tester) async {
    serverIs(_conflict());
    when(() => resolver.keepMine('order-1')).thenAnswer((_) async {});
    await show(tester);

    await tester.tap(find.text('Keep mine'));
    await tester.pumpAndSettle();

    verify(() => resolver.keepMine('order-1')).called(1);
    verify(() => engine.sync()).called(1);
    expect(find.text('open'), findsOneWidget);
  });

  testWidgets('using the server version asks before losing the changes', (
    tester,
  ) async {
    serverIs(_conflict());
    when(() => resolver.useServer('order-1')).thenAnswer((_) async {});
    await show(tester);

    await tester.tap(find.text('Use the server version'));
    await tester.pumpAndSettle();
    expect(
      find.text('Your changes to this order will be lost.'),
      findsOneWidget,
    );
    verifyNever(() => resolver.useServer(any()));

    await tester.tap(find.text('Use server version'));
    await tester.pumpAndSettle();

    verify(() => resolver.useServer('order-1')).called(1);
    expect(find.text('open'), findsOneWidget);
  });

  testWidgets('cancelling the confirmation keeps the conflict', (tester) async {
    serverIs(_conflict());
    await show(tester);

    await tester.tap(find.text('Use the server version'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    verifyNever(() => resolver.useServer(any()));
    expect(find.text('Resolve conflict'), findsOneWidget);
  });

  testWidgets('an order deleted on the server can only be discarded', (
    tester,
  ) async {
    serverIs(const OrderConflict(server: null, canKeepMine: false));
    when(() => resolver.discard('order-1')).thenAnswer((_) async {});
    await show(tester);

    expect(find.text('This order was deleted on the server.'), findsOneWidget);
    expect(find.text('Server version'), findsNothing);
    expect(find.text('Keep mine'), findsNothing);
    expect(find.text('Use the server version'), findsNothing);

    await tester.tap(find.text('Discard my order'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();

    verify(() => resolver.discard('order-1')).called(1);
    expect(find.text('orders list'), findsOneWidget);
  });

  testWidgets('without a connection it says so and can try again', (
    tester,
  ) async {
    when(() => resolver.fetchConflict('order-1'))
        .thenThrow(const NetworkException('offline'));
    await show(tester);

    expect(
      find.text('Connect to the internet to compare with the server.'),
      findsOneWidget,
    );

    serverIs(_conflict());
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(find.text('Theirs'), findsOneWidget);
  });
}
