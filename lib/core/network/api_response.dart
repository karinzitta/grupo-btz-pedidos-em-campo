import 'api_exception.dart';

typedef Json = Map<String, Object?>;

class PageMeta {
  const PageMeta({
    required this.currentPage,
    required this.perPage,
    required this.total,
    required this.lastPage,
  });

  final int currentPage;
  final int perPage;
  final int total;
  final int lastPage;

  bool get hasNextPage => currentPage < lastPage;
}

class ApiResponse {
  const ApiResponse({required this.statusCode, required this.data, this.meta});

  factory ApiResponse.parse(Object? body, {required int statusCode}) {
    if (body case {'data': final Object? data}) {
      final meta = switch (body['meta']) {
        null => null,
        {
          'current_page': final int currentPage,
          'per_page': final int perPage,
          'total': final int total,
          'last_page': final int lastPage,
        } =>
          PageMeta(
            currentPage: currentPage,
            perPage: perPage,
            total: total,
            lastPage: lastPage,
          ),
        _ => throw UnexpectedResponseException(
          'Malformed pagination meta',
          statusCode: statusCode,
        ),
      };
      return ApiResponse(statusCode: statusCode, data: data, meta: meta);
    }
    throw UnexpectedResponseException(
      'Response is missing the "data" envelope',
      statusCode: statusCode,
    );
  }

  final int statusCode;
  final Object? data;
  final PageMeta? meta;

  Json get object => switch (data) {
    final Json json => json,
    _ => throw UnexpectedResponseException(
      'Expected an object in "data"',
      statusCode: statusCode,
    ),
  };

  List<Json> get list => switch (data) {
    final List<Object?> items => [
      for (final item in items)
        if (item is Json)
          item
        else
          throw UnexpectedResponseException(
            'Expected objects in the "data" list',
            statusCode: statusCode,
          ),
    ],
    _ => throw UnexpectedResponseException(
      'Expected a list in "data"',
      statusCode: statusCode,
    ),
  };
}
