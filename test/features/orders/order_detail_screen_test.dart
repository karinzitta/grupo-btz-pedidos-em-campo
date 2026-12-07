import '../../support/localized_app.dart';

import 'package:field_orders/core/database/app_database.dart';
import 'package:field_orders/core/database/enums.dart';
import 'package:field_orders/core/money.dart';
import 'package:field_orders/core/sync/sync_engine.dart';
import 'package:field_orders/features/auth/domain/app_user.dart';
import 'package:field_orders/features/auth/domain/auth_state.dart';
import 'package:field_orders/features/auth/presentation/auth_notifier.dart';
import 'package:field_orders/features/orders/data/orders_repository.dart';
import 'package:field_orders/features/orders/data/sync_engine_provider.dart';
import 'package:field_orders/features/orders/presentation/order_detail_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockOrdersRepository extends Mock implements OrdersRepository {}

class _MockSyncEngine extends Mock implements SyncEngine {}

class _SignedInAs extends Auth {
  _SignedInAs(this.role);

  final UserRole role;

  @override
  Future<AuthState> build() async => SignedIn(
    AppUser(uuid: 'user-1', name: 'Sam', email: 'sam@example.com', role: role),
  );
}

OrderDetail _detail(
  OrderStatus status, {
  SyncStatus syncStatus = SyncStatus.synced,
}) {
  final now = DateTime.utc(2026, 12, 4, 10);
  return OrderDetail(
    order: Order(
      localId: 'order-1',
      serverUuid: 'order-1',
      customerUuid: 'customer-1',
      customerName: 'Mercado Bom Preço Ltda',
      status: status,
      total: Money.parse('18.90'),
      version: 1,
      syncStatus: syncStatus,
      createdAt: now,
      updatedAt: now,
    ),
    items: [
      OrderItem(
        id: 1,
        orderLocalId: 'order-1',
        productUuid: 'product-1',
        productName: 'Coffee',
        quantity: 1,
        unitPrice: Money.parse('18.90'),
        total: Money.parse('18.90'),
        position: 1,
      ),
    ],
  );
}

void main() {
  late _MockOrdersRepository repository;
  late _MockSyncEngine engine;

  setUpAll(() => registerFallbackValue(OrderStatus.draft));

  setUp(() {
    repository = _MockOrdersRepository();
    when(() => repository.fetchDetail(any())).thenAnswer((_) async {});
    engine = _MockSyncEngine();
    when(() => engine.sync()).thenAnswer((_) async {});
    when(() => repository.changeStatus(any(), any())).thenAnswer((_) async {});
  });

  Future<void> show(
    WidgetTester tester,
    OrderDetail detail, {
    UserRole role = UserRole.seller,
  }) async {
    when(() => repository.watchOrder('order-1'))
        .thenAnswer((_) => Stream.value(detail));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ordersRepositoryProvider.overrideWithValue(repository),
          syncEngineProvider.overrideWithValue(engine),
          authProvider.overrideWith(() => _SignedInAs(role)),
        ],
        child: localizedApp(home: const OrderDetailScreen(localId: 'order-1')),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('a failure to load the order offers to try again', (
    tester,
  ) async {
    when(() => repository.watchOrder('order-1'))
        .thenAnswer((_) => Stream.error(StateError('disk')));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ordersRepositoryProvider.overrideWithValue(repository),
          syncEngineProvider.overrideWithValue(engine),
          authProvider.overrideWith(() => _SignedInAs(UserRole.seller)),
        ],
        child: localizedApp(home: const OrderDetailScreen(localId: 'order-1')),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Could not load this order.'), findsOneWidget);
    expect(find.textContaining('disk'), findsNothing);

    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    verify(() => repository.watchOrder('order-1')).called(2);
  });

  testWidgets('a draft can be marked as sent after confirming', (tester) async {
    await show(tester, _detail(OrderStatus.draft));

    await tester.tap(find.text('Mark as sent'));
    await tester.pumpAndSettle();
    expect(find.text('Mark as sent?'), findsOneWidget);
    verifyNever(() => repository.changeStatus(any(), any()));

    await tester.tap(find.text('Mark as sent').last);
    await tester.pumpAndSettle();

    verify(() => repository.changeStatus('order-1', OrderStatus.sent))
        .called(1);
    verify(() => engine.sync()).called(1);
  });

  testWidgets('cancelling the dialog changes nothing', (tester) async {
    await show(tester, _detail(OrderStatus.draft));

    await tester.tap(find.text('Mark as sent'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    verifyNever(() => repository.changeStatus(any(), any()));
  });

  testWidgets('a seller cannot invoice a sent order', (tester) async {
    await show(tester, _detail(OrderStatus.sent));

    expect(find.textContaining('Mark as'), findsNothing);
  });

  testWidgets('an admin can invoice a sent order', (tester) async {
    await show(tester, _detail(OrderStatus.sent), role: UserRole.admin);

    expect(find.text('Mark as invoiced'), findsOneWidget);
  });

  testWidgets('an invoiced order has no next step', (tester) async {
    await show(tester, _detail(OrderStatus.invoiced), role: UserRole.admin);

    expect(find.textContaining('Mark as'), findsNothing);
  });

  testWidgets('a conflicted order waits for its resolution', (tester) async {
    await show(
      tester,
      _detail(OrderStatus.draft, syncStatus: SyncStatus.conflict),
    );

    expect(find.textContaining('Mark as'), findsNothing);
  });

  testWidgets('shows where the order stands with the server', (tester) async {
    await show(
      tester,
      _detail(OrderStatus.draft, syncStatus: SyncStatus.pending),
    );

    expect(find.text('Pending'), findsOneWidget);
  });

  testWidgets('a conflicted order points to its resolution', (tester) async {
    await show(
      tester,
      _detail(OrderStatus.draft, syncStatus: SyncStatus.conflict),
    );

    expect(find.text('Conflict'), findsOneWidget);
    expect(find.text('Review the conflict'), findsOneWidget);
    expect(find.text('Edit'), findsNothing);
  });

  testWidgets('an order without a conflict has nothing to review', (
    tester,
  ) async {
    await show(tester, _detail(OrderStatus.draft));

    expect(find.text('Review the conflict'), findsNothing);
  });
}
