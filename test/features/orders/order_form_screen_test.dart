import '../../support/localized_app.dart';

import 'package:field_orders/core/database/app_database.dart';
import 'package:field_orders/core/money.dart';
import 'package:field_orders/core/sync/sync_engine.dart';
import 'package:field_orders/core/widgets/action_bar.dart';
import 'package:field_orders/features/catalog/data/catalog_repository.dart';
import 'package:field_orders/features/orders/data/orders_repository.dart';
import 'package:field_orders/features/orders/data/sync_engine_provider.dart';
import 'package:field_orders/features/orders/domain/order_draft.dart';
import 'package:field_orders/features/orders/presentation/order_form_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

class _MockOrdersRepository extends Mock implements OrdersRepository {}

class _MockSyncEngine extends Mock implements SyncEngine {}

class _FakeDraft extends Fake implements OrderDraft {}

void main() {
  late _MockOrdersRepository repository;
  late _MockSyncEngine engine;

  setUpAll(() => registerFallbackValue(_FakeDraft()));

  setUp(() {
    repository = _MockOrdersRepository();
    when(() => repository.createOrder(any())).thenAnswer((_) async => 'new');
    engine = _MockSyncEngine();
    when(() => engine.sync()).thenAnswer((_) async {});
  });

  Future<void> openForm(
    WidgetTester tester, {
    List<Customer> customers = const [],
    List<Product> products = const [],
  }) async {
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, _) => Scaffold(
            body: TextButton(
              onPressed: () => context.push('/form'),
              child: const Text('open'),
            ),
          ),
        ),
        GoRoute(path: '/form', builder: (_, _) => const OrderFormScreen()),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ordersRepositoryProvider.overrideWithValue(repository),
          syncEngineProvider.overrideWithValue(engine),
          customersProvider.overrideWithValue(AsyncData(customers)),
          activeProductsProvider.overrideWithValue(AsyncData(products)),
        ],
        child: localizedApp(router: router),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  const customer = Customer(
    uuid: 'customer-1',
    name: 'Mercado Bom Preço Ltda',
    document: '12.345.678/0001-90',
    city: 'São Paulo',
    state: 'SP',
  );
  final coffee = Product(
    uuid: 'product-1',
    sku: 'COF-1',
    name: 'Coffee',
    unit: 'UN',
    price: Money.parse('18.90'),
    active: true,
  );

  testWidgets('says when the catalog has not been downloaded yet', (
    tester,
  ) async {
    await openForm(tester);

    expect(find.textContaining('Connect once'), findsOneWidget);
  });

  testWidgets('does not save without a customer and a product', (tester) async {
    await openForm(tester, customers: [customer], products: [coffee]);

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Choose a customer'), findsOneWidget);
    expect(find.text('Choose a product'), findsOneWidget);
    verifyNever(() => repository.createOrder(any()));
  });

  testWidgets('an error goes away as soon as its field is fixed', (
    tester,
  ) async {
    await openForm(tester, customers: [customer], products: [coffee]);

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Choose a customer'), findsOneWidget);
    expect(find.text('Choose a product'), findsOneWidget);

    await tester.tap(find.text('Customer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mercado Bom Preço Ltda').last);
    await tester.pumpAndSettle();

    expect(find.text('Choose a customer'), findsNothing);
    expect(find.text('Choose a product'), findsOneWidget);
  });

  testWidgets('a failed save says so and lets the user try again', (
    tester,
  ) async {
    when(() => repository.createOrder(any())).thenThrow(StateError('disk'));
    await openForm(tester, customers: [customer], products: [coffee]);

    await tester.tap(find.text('Customer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mercado Bom Preço Ltda').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Product'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Coffee').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Could not save the order. Try again.'), findsOneWidget);
    verifyNever(() => engine.sync());
    expect(
      tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Save')),
      isA<FilledButton>().having((b) => b.onPressed, 'onPressed', isNotNull),
    );

    when(() => repository.createOrder(any())).thenAnswer((_) async => 'new');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    verify(() => engine.sync()).called(1);
    expect(find.text('open'), findsOneWidget);
  });

  testWidgets('saves the order with an estimated total and tries to sync', (
    tester,
  ) async {
    await openForm(tester, customers: [customer], products: [coffee]);

    await tester.tap(find.text('Customer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mercado Bom Preço Ltda').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Product'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Coffee').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Qty'), '3');
    await tester.pump();

    expect(
      find.descendant(
        of: find.byType(ActionBar),
        matching: find.text('R\$ 56.70'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    final draft =
        verify(() => repository.createOrder(captureAny())).captured.single
            as OrderDraft;
    expect(draft.customerUuid, 'customer-1');
    expect(draft.items.single.quantity, 3);
    expect(draft.total, const Money.fromCents(5670));
    verify(() => engine.sync()).called(1);
    expect(find.text('open'), findsOneWidget);
  });
}
