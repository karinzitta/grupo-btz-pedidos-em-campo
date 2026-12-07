import 'package:dio/dio.dart';

import 'env.dart';
import 'seed_data.dart';

typedef _Json = Map<String, Object?>;

const sellerEmail = 'seller@example.com';

/// The orders the screenshots start from, all drafts: the server only deletes
/// those, and the run cleans up after itself. The first one is the order that
/// ends up in conflict, so its numbers match the conflict screen: 3 boxes of
/// beans and 2 coffees, 289,80 in total.
const _fixtures = [
  (
    customer: 'Empório Vale Verde Ltda',
    notes: 'Entregar antes do meio-dia',
    items: {'Caixa de Feijão Preto (12 x 1kg)': 3, 'Café Torrado 500g': 2},
  ),
  (
    customer: 'Padaria Pão Quente Ltda',
    notes: null,
    items: {'Café Torrado 500g': 2},
  ),
  (
    customer: 'Atacado Três Irmãos Ltda',
    notes: null,
    items: {'Café Torrado 500g': 1},
  ),
  (
    customer: 'Mercado Bom Preço Ltda',
    notes: null,
    items: {'Arroz Branco 1kg': 7},
  ),
];

class DemoServer {
  DemoServer(this._dio);

  final Dio _dio;

  var _before = <String>{};
  String? _conflictOrder;

  /// Remembers what the seller already had, so cleaning up later touches
  /// nothing but what this run created.
  Future<void> signIn() async {
    final login = await _call(
      'POST',
      '/auth/login',
      body: {'email': sellerEmail, 'password': demoPassword},
    );
    _dio.options.headers['Authorization'] = 'Bearer ${login['access_token']}';
    _before = {for (final order in await _orders()) order['uuid']! as String};
  }

  Future<void> createFixtures() async {
    final customers = await _byName('/candidate/customers');
    final products = await _byName('/candidate/products');
    for (final fixture in _fixtures.reversed) {
      final created = await _call(
        'POST',
        '/orders',
        body: {
          'customer_uuid': _uuid(customers, fixture.customer),
          'notes': fixture.notes,
          'items': [
            for (final item in fixture.items.entries)
              {
                'product_uuid': _uuid(products, item.key),
                'quantity': item.value,
              },
          ],
        },
      );
      final uuid = created['uuid']! as String;
      if (fixture.customer == _fixtures.first.customer) _conflictOrder = uuid;
      await Future<void>.delayed(const Duration(milliseconds: 1200));
    }
  }

  /// The change someone else makes while the phone is offline: it bumps the
  /// version, so the update waiting on the device is answered with a 409.
  Future<void> changeConflictOrder() async {
    final uuid = _conflictOrder!;
    final order = await _call('GET', '/orders/$uuid');
    await _call(
      'PUT',
      '/orders/$uuid',
      body: {
        'customer_uuid': (order['customer']! as _Json)['uuid'],
        'notes': 'Cliente pediu para entregar à tarde',
        'items': [
          for (final item in order['items']! as List<Object?>)
            {'product_uuid': (item! as _Json)['product_uuid'], 'quantity': 3},
        ],
        'version': order['version'],
      },
    );
  }

  Future<int> deleteCreated() async {
    var deleted = 0;
    for (final order in await _orders()) {
      final uuid = order['uuid']! as String;
      if (_before.contains(uuid)) continue;
      await _call(
        'DELETE',
        '/orders/$uuid',
        body: {'version': order['version']},
      );
      deleted++;
    }
    return deleted;
  }

  Future<List<_Json>> _orders() async {
    final orders = <_Json>[];
    var page = 1;
    while (true) {
      final response = await _send(
        'GET',
        '/orders',
        query: {'page': page, 'per_page': 100},
      );
      orders.addAll(_list(response.data));
      final lastPage = _lastPage(response.data);
      if (page >= lastPage) return orders;
      page++;
    }
  }

  Future<Map<String, String>> _byName(String path) async {
    final response = await _send('GET', path, query: {'per_page': 100});
    return {
      for (final item in _list(response.data))
        item['name']! as String: item['uuid']! as String,
    };
  }

  String _uuid(Map<String, String> byName, String name) =>
      byName[name] ??
      (throw ToolFailure('"$name" is missing. Run tool/seed.dart first.'));

  Future<_Json> _call(String method, String path, {Object? body}) async {
    final response = await _send(method, path, body: body);
    final data = response.data;
    return data is _Json && data['data'] is _Json
        ? data['data']! as _Json
        : const {};
  }

  Future<Response<Object?>> _send(
    String method,
    String path, {
    Map<String, Object?>? query,
    Object? body,
  }) async {
    final response = await _dio.request<Object?>(
      path,
      queryParameters: query,
      data: body,
      options: Options(method: method, validateStatus: (_) => true),
    );
    final status = response.statusCode ?? 0;
    if (status < 200 || status >= 300) {
      throw ToolFailure('$method $path answered $status: ${response.data}');
    }
    return response;
  }

  List<_Json> _list(Object? body) => [
    if (body is _Json && body['data'] is List<Object?>)
      for (final item in body['data']! as List<Object?>) item! as _Json,
  ];

  int _lastPage(Object? body) => switch (body) {
    {'meta': {'last_page': final int lastPage}} => lastPage,
    _ => 1,
  };
}
