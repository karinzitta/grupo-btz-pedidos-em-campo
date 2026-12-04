import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:field_orders/core/network/api_client.dart';
import 'package:field_orders/core/network/api_exception.dart';
import 'package:flutter_test/flutter_test.dart';

typedef _Responder = ResponseBody Function(RequestOptions options);

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this._respond);

  final _Responder _respond;
  final requests = <RequestOptions>[];

  List<String> get calls => [for (final r in requests) '${r.method} ${r.path}'];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return _respond(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(
  int status,
  Object body, {
  Map<String, List<String>> headers = const {},
}) => ResponseBody.fromString(
  jsonEncode(body),
  status,
  headers: {
    Headers.contentTypeHeader: [Headers.jsonContentType],
    ...headers,
  },
);

ResponseBody _error(int status, [String message = 'nope']) =>
    _json(status, {'status': status, 'message': message, 'errors': null});

ResponseBody _ok(Object? data) =>
    _json(200, {'status': 200, 'message': 'ok', 'data': data});

DioException _connectionError(RequestOptions options) =>
    DioException.connectionError(requestOptions: options, reason: 'offline');

ApiClient _client(
  _FakeAdapter adapter, {
  String? token = 'user-token',
  AuthFailureHandler? onAuthFailure,
}) => ApiClient(
  apiKey: () => 'the-key',
  token: () => token,
  onAuthFailure: onAuthFailure,
  httpClientAdapter: adapter,
);

void main() {
  group('headers', () {
    test('order routes carry the key and the bearer token', () async {
      final adapter = _FakeAdapter((_) => _ok([]));

      await _client(adapter).get('/orders');

      final headers = adapter.requests.single.headers;
      expect(headers['X-Api-Key'], 'the-key');
      expect(headers['Authorization'], 'Bearer user-token');
    });

    test('key-only routes never get the bearer token', () async {
      final adapter = _FakeAdapter((_) => _ok([]));
      final client = _client(adapter);

      await client.get('/candidate/customers');
      await client.post('/auth/login', body: {'email': 'a', 'password': 'b'});

      for (final request in adapter.requests) {
        expect(request.headers['X-Api-Key'], 'the-key');
        expect(request.headers, isNot(contains('Authorization')));
      }
    });

    test(
      'asks for JSON so validation errors do not turn into redirects',
      () async {
        final adapter = _FakeAdapter((_) => _ok(null));

        await _client(adapter).get('/auth/me');

        expect(adapter.requests.single.headers['Accept'], 'application/json');
      },
    );

    test('omits the bearer header when there is no token', () async {
      final adapter = _FakeAdapter((_) => _ok([]));

      await _client(adapter, token: null).get('/orders');

      expect(adapter.requests.single.headers, isNot(contains('Authorization')));
    });
  });

  group('successful responses', () {
    test('exposes the envelope data and pagination meta', () async {
      final adapter = _FakeAdapter(
        (_) => _json(200, {
          'status': 200,
          'message': 'ok',
          'data': [
            {'uuid': 'a'},
          ],
          'meta': {
            'current_page': 1,
            'per_page': 15,
            'total': 20,
            'last_page': 2,
          },
        }),
      );

      final response = await _client(adapter).get('/orders');

      expect(response.list.single['uuid'], 'a');
      expect(response.meta!.lastPage, 2);
      expect(response.meta!.hasNextPage, isTrue);
    });

    test('a body without the envelope is an unexpected response', () async {
      final adapter = _FakeAdapter((_) => _json(200, {'uuid': 'a'}));

      await expectLater(
        _client(adapter).get('/orders/a'),
        throwsA(isA<UnexpectedResponseException>()),
      );
    });

    test(
      'asking for an object when data is a list is an unexpected response',
      () async {
        final adapter = _FakeAdapter((_) => _ok([]));

        final response = await _client(adapter).get('/orders');

        expect(
          () => response.object,
          throwsA(isA<UnexpectedResponseException>()),
        );
      },
    );
  });

  group('401', () {
    test('on a key-only route means the key, without probing', () async {
      final adapter = _FakeAdapter((_) => _error(401));

      await expectLater(
        _client(adapter).get('/candidate/products'),
        throwsA(isA<InvalidApiKeyException>()),
      );
      expect(adapter.calls, ['GET /candidate/products']);
    });

    test(
      'on an order route is an expired session when the key is still valid',
      () async {
        final adapter = _FakeAdapter(
          (o) => o.path == '/candidate' ? _ok({}) : _error(401),
        );

        await expectLater(
          _client(adapter).get('/orders'),
          throwsA(isA<SessionExpiredException>()),
        );
        expect(adapter.calls, ['GET /orders', 'GET /candidate']);
      },
    );

    test('probes the key without the bearer token', () async {
      final adapter = _FakeAdapter(
        (o) => o.path == '/candidate' ? _ok({}) : _error(401),
      );

      await expectLater(
        _client(adapter).get('/orders'),
        throwsA(isA<SessionExpiredException>()),
      );

      expect(adapter.requests.last.headers['X-Api-Key'], 'the-key');
      expect(adapter.requests.last.headers, isNot(contains('Authorization')));
    });

    test(
      'on an order route is an invalid key when the probe is rejected too',
      () async {
        final adapter = _FakeAdapter((_) => _error(401));

        await expectLater(
          _client(adapter).get('/orders'),
          throwsA(isA<InvalidApiKeyException>()),
        );
        expect(adapter.calls, ['GET /orders', 'GET /candidate']);
      },
    );

    test('on login with a valid key means wrong email or password', () async {
      final adapter = _FakeAdapter(
        (o) => o.path == '/candidate' ? _ok({}) : _error(401),
      );

      await expectLater(
        _client(adapter).post('/auth/login', body: {}),
        throwsA(isA<WrongCredentialsException>()),
      );
    });

    test('on login with a rejected key means the key', () async {
      final adapter = _FakeAdapter((_) => _error(401));

      await expectLater(
        _client(adapter).post('/auth/login', body: {}),
        throwsA(isA<InvalidApiKeyException>()),
      );
    });

    test('reports an expired session to the auth failure handler', () async {
      final reported = <ApiException>[];
      final adapter = _FakeAdapter(
        (o) => o.path == '/candidate' ? _ok({}) : _error(401),
      );

      await expectLater(
        _client(adapter, onAuthFailure: reported.add).get('/orders'),
        throwsA(isA<SessionExpiredException>()),
      );

      expect(reported, [isA<SessionExpiredException>()]);
    });

    test('reports a rejected key to the auth failure handler', () async {
      final reported = <ApiException>[];
      final adapter = _FakeAdapter((_) => _error(401));

      await expectLater(
        _client(adapter, onAuthFailure: reported.add).get('/orders'),
        throwsA(isA<InvalidApiKeyException>()),
      );

      expect(reported, [isA<InvalidApiKeyException>()]);
    });

    test('wrong login credentials are not a lost session', () async {
      final reported = <ApiException>[];
      final adapter = _FakeAdapter(
        (o) => o.path == '/candidate' ? _ok({}) : _error(401),
      );

      await expectLater(
        _client(
          adapter,
          onAuthFailure: reported.add,
        ).post('/auth/login', body: {}),
        throwsA(isA<WrongCredentialsException>()),
      );

      expect(reported, isEmpty);
    });

    test('a network failure during the probe surfaces as offline', () async {
      final adapter = _FakeAdapter((o) {
        if (o.path == '/candidate') throw _connectionError(o);
        return _error(401);
      });

      await expectLater(
        _client(adapter).get('/orders'),
        throwsA(isA<NetworkException>()),
      );
    });
  });

  group('other failures', () {
    final cases = <int, TypeMatcher<ApiException>>{
      403: isA<ForbiddenException>(),
      404: isA<NotFoundException>(),
      409: isA<ConflictException>(),
      500: isA<ServerException>(),
      503: isA<ServerException>(),
      400: isA<UnexpectedResponseException>(),
    };
    for (final MapEntry(key: status, value: matcher) in cases.entries) {
      test(
        'maps $status to a typed exception carrying the server message',
        () async {
          final adapter = _FakeAdapter((_) => _error(status, 'server said so'));

          await expectLater(
            _client(adapter).get('/orders/x'),
            throwsA(
              matcher.having((e) => e.message, 'message', 'server said so'),
            ),
          );
          expect(adapter.requests, hasLength(1));
        },
      );
    }

    test('422 keeps the errors per field', () async {
      final adapter = _FakeAdapter(
        (_) => _json(422, {
          'status': 422,
          'message': 'Validation failed',
          'errors': {
            'items': ['The items field is required.'],
            'notes': ['Too long.', 'Another.'],
          },
        }),
      );

      await expectLater(
        _client(adapter).post('/orders', body: {}),
        throwsA(
          isA<ValidationException>().having((e) => e.fieldErrors, 'errors', {
            'items': ['The items field is required.'],
            'notes': ['Too long.', 'Another.'],
          }),
        ),
      );
    });

    test('a 5xx with a non-JSON body still maps to a server error', () async {
      final adapter = _FakeAdapter(
        (_) => ResponseBody.fromString(
          '<html>Bad gateway</html>',
          502,
          headers: {
            Headers.contentTypeHeader: ['text/html'],
          },
        ),
      );

      await expectLater(
        _client(adapter).get('/orders'),
        throwsA(
          isA<ServerException>().having((e) => e.statusCode, 'status', 502),
        ),
      );
    });
  });

  group('429', () {
    test('reports Retry-After in seconds and does not retry', () async {
      final adapter = _FakeAdapter(
        (_) => _json(
          429,
          {'status': 429, 'message': 'Too many'},
          headers: {
            'retry-after': ['30'],
          },
        ),
      );

      await expectLater(
        _client(adapter).post('/orders', body: {}),
        throwsA(
          isA<RateLimitedException>().having(
            (e) => e.retryAfter,
            'retryAfter',
            const Duration(seconds: 30),
          ),
        ),
      );
      expect(adapter.requests, hasLength(1));
    });

    test(
      'leaves retryAfter empty when the header is missing or unusable',
      () async {
        for (final headers in [
          <String, List<String>>{},
          {
            'retry-after': ['soon'],
          },
        ]) {
          final adapter = _FakeAdapter(
            (_) =>
                _json(429, {'status': 429, 'message': 'x'}, headers: headers),
          );

          await expectLater(
            _client(adapter).get('/orders'),
            throwsA(
              isA<RateLimitedException>().having(
                (e) => e.retryAfter,
                'retryAfter',
                isNull,
              ),
            ),
          );
        }
      },
    );
  });

  group('connectivity', () {
    test('connection errors and timeouts are network exceptions', () async {
      final failures = <DioException Function(RequestOptions)>[
        _connectionError,
        (o) => DioException.connectionTimeout(
          timeout: const Duration(seconds: 1),
          requestOptions: o,
        ),
        (o) => DioException.receiveTimeout(
          timeout: const Duration(seconds: 1),
          requestOptions: o,
        ),
        (o) => DioException.sendTimeout(
          timeout: const Duration(seconds: 1),
          requestOptions: o,
        ),
      ];
      for (final failure in failures) {
        final adapter = _FakeAdapter((o) => throw failure(o));

        await expectLater(
          _client(adapter).get('/orders'),
          throwsA(isA<NetworkException>()),
        );
      }
    });

    test('a connection cut mid-request is a network exception', () async {
      final adapter = _FakeAdapter(
        (o) => throw DioException(
          requestOptions: o,
          error: const HttpException('Software caused connection abort'),
        ),
      );

      await expectLater(
        _client(adapter).get('/orders'),
        throwsA(isA<NetworkException>()),
      );
    });

    test(
      'an unknown failure that is not I/O is not hidden as offline',
      () async {
        final adapter = _FakeAdapter(
          (o) =>
              throw DioException(requestOptions: o, error: StateError('bug')),
        );

        await expectLater(
          _client(adapter).get('/orders'),
          throwsA(isA<DioException>()),
        );
      },
    );
  });
}
