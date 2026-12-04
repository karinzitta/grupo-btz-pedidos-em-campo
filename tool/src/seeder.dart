import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';

import 'seed_data.dart';

final class SeedFailure implements Exception {
  const SeedFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Creates the demo users, customers and products the app needs. Nothing is
/// retried, and [maxRequests] caps the total so a bug cannot flood the server.
class Seeder {
  Seeder(this._dio, {StringSink? out, this.maxRequests = 60})
    : _out = out ?? stdout;

  final Dio _dio;
  final StringSink _out;
  final int maxRequests;

  var _requests = 0;
  var _created = 0;
  var _skipped = 0;

  Future<void> run({bool dryRun = false}) async {
    for (final resource in seedResources) {
      final existing = dryRun
          ? const <String>{}
          : await _existingKeys(resource);
      for (final payload in resource.payloads) {
        final key = resource.normalizeKey(
          payload[resource.keyField]! as String,
        );
        if (existing.contains(key)) {
          _skip(resource, key, 'exists');
        } else if (dryRun) {
          _created++;
          _log('would create', resource, key);
        } else {
          await _create(resource, payload, key);
        }
      }
    }
    _out.writeln(
      dryRun
          ? 'Dry run: $_created would be created. No requests were sent.'
          : 'Done: $_created created, $_skipped already present.',
    );
  }

  Future<Set<String>> _existingKeys(SeedResource resource) async {
    final keys = <String>{};
    var page = 1;
    while (true) {
      final response = await _send(
        'GET',
        resource.path,
        query: {'page': page, 'per_page': 100},
      );
      if (response.statusCode != 200) {
        throw _rejected('Listing ${resource.label}s', response);
      }
      final body = response.data;
      if (body case {
        'data': final List<Object?> items,
        'meta': {'last_page': final int lastPage},
      }) {
        for (final item in items) {
          final value = item is Map<String, Object?>
              ? item[resource.keyField]
              : null;
          if (value is! String) {
            throw SeedFailure(
              'Unexpected ${resource.label} in the list response: no '
              '"${resource.keyField}" field.',
            );
          }
          keys.add(resource.normalizeKey(value));
        }
        if (page >= lastPage) return keys;
        page++;
      } else {
        throw SeedFailure(
          'Unexpected response listing ${resource.label}s: expected "data" '
          'and "meta.last_page".',
        );
      }
    }
  }

  Future<void> _create(
    SeedResource resource,
    Payload payload,
    String key,
  ) async {
    final response = await _send('POST', resource.path, body: payload);
    switch (response.statusCode) {
      case 201:
        _created++;
        _log('created', resource, key);
      case 409:
        _skip(resource, key, 'exists (409)');
      default:
        throw _rejected('Creating ${resource.label} $key', response);
    }
  }

  Future<Response<Object?>> _send(
    String method,
    String path, {
    Map<String, Object?>? query,
    Payload? body,
  }) {
    if (++_requests > maxRequests) {
      throw SeedFailure(
        'Aborting: more than $maxRequests requests in one run. This is a '
        'safety limit, not a server error.',
      );
    }
    return _dio.request<Object?>(
      path,
      queryParameters: query,
      data: body,
      options: Options(method: method, validateStatus: (_) => true),
    );
  }

  void _skip(SeedResource resource, String key, String reason) {
    _skipped++;
    _log('skip ($reason)', resource, key);
  }

  void _log(String action, SeedResource resource, String key) {
    _out.writeln('${action.padRight(18)}${resource.label.padRight(10)}$key');
  }

  SeedFailure _rejected(String action, Response<Object?> response) {
    final status = response.statusCode;
    if (status == 401) {
      return const SeedFailure(
        'The API key was rejected (401). Check API_KEY in env.json.',
      );
    }
    if (status == 429) {
      final retryAfter = response.headers.value('retry-after');
      return SeedFailure(
        'Rate limited (429).'
        '${retryAfter == null ? '' : ' Retry after ${retryAfter}s.'} '
        'Nothing more was sent.',
      );
    }
    final body = response.data;
    final message = body is Map<String, Object?> ? body['message'] : null;
    final errors = body is Map<String, Object?> ? body['errors'] : null;
    return SeedFailure(
      '$action failed ($status): ${message ?? 'no message'}'
      '${errors == null ? '' : ' ${jsonEncode(errors)}'}',
    );
  }
}
