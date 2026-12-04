import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../tool/src/seed_data.dart';
import '../../tool/src/seeder.dart';

class _FakeApi {
  _FakeApi._(this._server) {
    _server.listen(_handle);
  }

  static Future<_FakeApi> start() async =>
      _FakeApi._(await HttpServer.bind(InternetAddress.loopbackIPv4, 0));

  final HttpServer _server;
  final stored = <String, List<Payload>>{
    '/candidate/users': [],
    '/candidate/customers': [],
    '/candidate/products': [],
  };
  final requests = <String>[];

  int? forcedStatus;
  int? lastPageOverride;
  Set<String> conflictOn = {};

  String get baseUrl => 'http://127.0.0.1:${_server.port}/api/v1';

  int get posts => requests.where((r) => r.startsWith('POST')).length;

  Future<void> close() => _server.close(force: true);

  Future<void> _handle(HttpRequest request) async {
    final path = request.uri.path.replaceFirst('/api/v1', '');
    requests.add('${request.method} $path');

    final status = forcedStatus;
    if (status != null) {
      await _reply(request, status, {'status': status, 'message': 'forced'});
      return;
    }

    final items = stored[path]!;
    if (request.method == 'GET') {
      final page = int.parse(request.uri.queryParameters['page']!);
      final perPage = int.parse(request.uri.queryParameters['per_page']!);
      final pageItems = items.skip((page - 1) * perPage).take(perPage).toList();
      await _reply(request, 200, {
        'data': pageItems,
        'meta': {
          'current_page': page,
          'last_page': lastPageOverride ?? (items.length / perPage).ceil(),
        },
      });
      return;
    }

    final payload =
        jsonDecode(await utf8.decoder.bind(request).join()) as Payload;
    final resource = seedResources.firstWhere((r) => r.path == path);
    if (conflictOn.contains(payload[resource.keyField])) {
      await _reply(request, 409, {'status': 409, 'message': 'taken'});
      return;
    }
    items.add(payload);
    await _reply(request, 201, {'status': 201, 'data': payload});
  }

  Future<void> _reply(HttpRequest request, int status, Object body) async {
    request.response
      ..statusCode = status
      ..headers.contentType = ContentType.json
      ..write(jsonEncode(body));
    await request.response.close();
  }
}

void main() {
  late _FakeApi api;
  late Dio dio;
  late StringBuffer output;
  final totalPayloads = seedResources.fold<int>(
    0,
    (sum, r) => sum + r.payloads.length,
  );

  setUp(() async {
    api = await _FakeApi.start();
    dio = Dio(BaseOptions(baseUrl: api.baseUrl));
    output = StringBuffer();
  });

  tearDown(() => api.close());

  Seeder seeder({int maxRequests = 60}) =>
      Seeder(dio, out: output, maxRequests: maxRequests);

  test('creates every user, customer and product on an empty server', () async {
    await seeder().run();

    expect(api.posts, totalPayloads);
    expect(api.stored['/candidate/users'], hasLength(2));
    expect(api.stored['/candidate/customers'], hasLength(6));
    expect(api.stored['/candidate/products'], hasLength(8));
  });

  test('a second run creates nothing', () async {
    await seeder().run();
    final postsAfterFirstRun = api.posts;

    await Seeder(dio, out: output).run();

    expect(api.posts, postsAfterFirstRun);
    expect(output.toString(), contains('Done: 0 created, $totalPayloads'));
  });

  test(
    'matches existing records regardless of case and document mask',
    () async {
      api.stored['/candidate/users']!.add({'email': 'ADMIN@Example.com'});
      api.stored['/candidate/customers']!.add({'document': '12345678000195'});
      api.stored['/candidate/products']!.add({'sku': 'cafe-500'});

      await seeder().run();

      expect(api.posts, totalPayloads - 3);
    },
  );

  test('treats a 409 on create as already present and keeps going', () async {
    api.conflictOn = {'admin@example.com'};

    await seeder().run();

    expect(api.stored['/candidate/users'], hasLength(1));
    expect(api.posts, totalPayloads);
    expect(
      output.toString(),
      contains('Done: ${totalPayloads - 1} created, 1'),
    );
  });

  test('reads every page when listing existing records', () async {
    api.stored['/candidate/products']!.addAll(
      List.generate(130, (i) => {'sku': 'EXTRA-$i'}),
    );

    await seeder().run();

    final productGets = api.requests.where(
      (r) => r == 'GET /candidate/products',
    );
    expect(productGets, hasLength(2));
  });

  test('a rejected key stops the run after a single request', () async {
    api.forcedStatus = 401;

    await expectLater(
      seeder().run(),
      throwsA(
        isA<SeedFailure>().having((f) => f.message, 'message', contains('401')),
      ),
    );
    expect(api.requests, hasLength(1));
  });

  test('a validation error stops the run and reports the message', () async {
    api.forcedStatus = 422;

    await expectLater(
      seeder().run(),
      throwsA(
        isA<SeedFailure>().having(
          (f) => f.message,
          'message',
          contains('forced'),
        ),
      ),
    );
    expect(api.requests, hasLength(1));
  });

  test('stops at the request cap when pagination never ends', () async {
    api.lastPageOverride = 1000000;

    await expectLater(
      seeder(maxRequests: 5).run(),
      throwsA(isA<SeedFailure>()),
    );
    expect(api.requests, hasLength(5));
  });

  test('a dry run sends no requests', () async {
    await seeder().run(dryRun: true);

    expect(api.requests, isEmpty);
    expect(output.toString(), contains('$totalPayloads would be created'));
  });
}
