import 'package:drift/native.dart';
import 'package:field_orders/core/database/app_database.dart';
import 'package:field_orders/core/money.dart';
import 'package:field_orders/core/network/api_client.dart';
import 'package:field_orders/core/network/api_exception.dart';
import 'package:field_orders/core/network/api_response.dart';
import 'package:field_orders/features/catalog/data/catalog_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockApiClient extends Mock implements ApiClient {}

Json _customer(String uuid, String name, {String? phone}) => {
  'uuid': uuid,
  'name': name,
  'document': '12.345.678/0001-90',
  'city': 'Londrina',
  'state': 'PR',
  'phone': phone,
};

Json _product(
  String uuid,
  String name, {
  String price = '18.90',
  bool active = true,
}) => {
  'uuid': uuid,
  'sku': uuid.toUpperCase(),
  'name': name,
  'unit': 'UN',
  'price': price,
  'active': active,
};

ApiResponse _page(List<Json> rows, {required int page, required int last}) =>
    ApiResponse(
      statusCode: 200,
      data: rows,
      meta: PageMeta(
        currentPage: page,
        perPage: 100,
        total: rows.length,
        lastPage: last,
      ),
    );

void main() {
  late AppDatabase db;
  late _MockApiClient api;
  late CatalogRepository repository;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    api = _MockApiClient();
    repository = CatalogRepository(api: api, db: db);
  });
  tearDown(() => db.close());

  void serve({
    List<List<Json>> customers = const [[]],
    List<List<Json>> products = const [[]],
  }) {
    when(() => api.get(any(), query: any(named: 'query'))).thenAnswer((call) {
      final path = call.positionalArguments.first as String;
      final query = call.namedArguments[#query]! as Map<String, Object?>;
      final pages = path == '/candidate/customers' ? customers : products;
      final page = query['page']! as int;
      return Future.value(
        _page(pages[page - 1], page: page, last: pages.length),
      );
    });
  }

  test('stores customers and products with the price in cents', () async {
    serve(
      customers: [
        [_customer('c1', 'Mercado Bom Preço Ltda', phone: '43999990000')],
      ],
      products: [
        [_product('p1', 'Roasted Coffee 500g', price: '18.90')],
      ],
    );

    await repository.refresh();

    final customer = (await db.select(db.customers).get()).single;
    expect(customer.name, 'Mercado Bom Preço Ltda');
    expect(customer.phone, '43999990000');
    final product = (await db.select(db.products).get()).single;
    expect(product.price, const Money.fromCents(1890));
  });

  test('reads every page of a list', () async {
    serve(
      customers: [
        [_customer('c1', 'A'), _customer('c2', 'B')],
        [_customer('c3', 'C')],
      ],
    );

    await repository.refresh();

    expect(await db.select(db.customers).get(), hasLength(3));
  });

  test(
    'updates changed rows and drops the ones removed on the server',
    () async {
      serve(
        customers: [
          [_customer('c1', 'Old name'), _customer('c2', 'Closed')],
        ],
        products: [
          [_product('p1', 'Coffee', price: '10.00')],
        ],
      );
      await repository.refresh();

      serve(
        customers: [
          [_customer('c1', 'New name')],
        ],
        products: [
          [_product('p1', 'Coffee', price: '12.50')],
        ],
      );
      await repository.refresh();

      final customers = await db.select(db.customers).get();
      expect([for (final c in customers) c.name], ['New name']);
      final product = (await db.select(db.products).get()).single;
      expect(product.price, const Money.fromCents(1250));
    },
  );

  test('keeps the old cache when a page fails halfway', () async {
    serve(
      customers: [
        [_customer('c1', 'Cached')],
      ],
      products: [
        [_product('p1', 'Cached product')],
      ],
    );
    await repository.refresh();

    when(() => api.get(any(), query: any(named: 'query'))).thenAnswer((call) {
      final path = call.positionalArguments.first as String;
      if (path == '/candidate/products') {
        throw const NetworkException('offline');
      }
      return Future.value(
        _page([_customer('c9', 'Would replace')], page: 1, last: 1),
      );
    });

    await expectLater(repository.refresh(), throwsA(isA<NetworkException>()));

    final customers = await db.select(db.customers).get();
    expect([for (final c in customers) c.name], ['Cached']);
    expect(await db.select(db.products).get(), hasLength(1));
  });

  test('the form lists customers and active products by name', () async {
    serve(
      customers: [
        [_customer('c1', 'Zeta'), _customer('c2', 'Alfa')],
      ],
      products: [
        [
          _product('p1', 'Sugar'),
          _product('p2', 'Salt', active: false),
          _product('p3', 'Coffee'),
        ],
      ],
    );
    await repository.refresh();

    final customers = await repository.watchCustomers().first;
    final products = await repository.watchActiveProducts().first;

    expect([for (final c in customers) c.name], ['Alfa', 'Zeta']);
    expect([for (final p in products) p.name], ['Coffee', 'Sugar']);
  });
}
