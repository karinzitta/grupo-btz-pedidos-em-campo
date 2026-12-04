import 'dart:async';

import 'package:field_orders/core/database/app_database.dart';
import 'package:field_orders/core/database/enums.dart';
import 'package:field_orders/core/money.dart';
import 'package:field_orders/core/network/api_exception.dart';
import 'package:field_orders/features/orders/data/orders_repository.dart';
import 'package:field_orders/features/orders/presentation/orders_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

class _MockOrdersRepository extends Mock implements OrdersRepository {}

Order _order(String name, {OrderStatus status = OrderStatus.draft}) {
  final created = DateTime.utc(2026, 12, 4, 15);
  return Order(
    localId: name,
    serverUuid: name,
    customerUuid: 'customer-1',
    customerName: name,
    status: status,
    total: Money.parse('18.90'),
    version: 1,
    syncStatus: SyncStatus.synced,
    createdAt: created,
    updatedAt: created,
  );
}

void main() {
  late _MockOrdersRepository repository;

  setUp(() {
    repository = _MockOrdersRepository();
    when(() => repository.fetchPage(any(), status: any(named: 'status')))
        .thenAnswer((_) async => false);
  });

  Future<void> show(WidgetTester tester, List<Order> saved) async {
    when(() => repository.watchOrders(status: any(named: 'status')))
        .thenAnswer((_) => Stream.value(saved));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [ordersRepositoryProvider.overrideWithValue(repository)],
        child: const MaterialApp(home: OrdersScreen()),
      ),
    );
  }

  testWidgets('shows a spinner until the first fetch finishes', (tester) async {
    final fetch = Completer<bool>();
    when(() => repository.fetchPage(any(), status: any(named: 'status')))
        .thenAnswer((_) => fetch.future);

    await show(tester, []);
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    fetch.complete(false);
    await tester.pumpAndSettle();
    expect(find.text('No orders yet.'), findsOneWidget);
  });

  testWidgets('lists the saved orders', (tester) async {
    await show(tester, [_order('Mercado Bom Preço Ltda')]);
    await tester.pumpAndSettle();

    expect(find.text('Mercado Bom Preço Ltda'), findsOneWidget);
    expect(find.text('Draft · 2026-12-04'), findsOneWidget);
    expect(find.text('R\$ 18.90'), findsOneWidget);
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

    verify(() => repository.watchOrders(status: OrderStatus.sent)).called(1);
    verify(() => repository.fetchPage(1, status: OrderStatus.sent)).called(1);
  });
}
