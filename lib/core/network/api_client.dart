import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';

import 'api_exception.dart';
import 'api_response.dart';
import 'api_routes.dart';
import 'auth_headers_interceptor.dart';

const defaultApiBaseUrl = 'https://ws-teste-mobile.grupobtz.com.br/api/v1';

typedef AuthFailureHandler = FutureOr<void> Function(ApiException failure);

/// Never retries or waits out a 429: that is the sync engine's call.
class ApiClient {
  ApiClient({
    required CredentialReader apiKey,
    required CredentialReader token,
    this._onAuthFailure,
    String baseUrl = defaultApiBaseUrl,
    HttpClientAdapter? httpClientAdapter,
  }) : _dio = Dio(
         BaseOptions(
           baseUrl: baseUrl,
           connectTimeout: const Duration(seconds: 10),
           receiveTimeout: const Duration(seconds: 20),
           // Without this the server may answer a validation error with a
           // redirect instead of a JSON 422.
           headers: {'Accept': 'application/json'},
         ),
       ) {
    _dio.interceptors.add(AuthHeadersInterceptor(apiKey: apiKey, token: token));
    if (httpClientAdapter != null) _dio.httpClientAdapter = httpClientAdapter;
  }

  final Dio _dio;
  final AuthFailureHandler? _onAuthFailure;

  Future<ApiResponse> get(String path, {Map<String, Object?>? query}) =>
      _send('GET', path, query: query);

  Future<ApiResponse> post(String path, {Object? body}) =>
      _send('POST', path, body: body);

  Future<ApiResponse> put(String path, {Object? body}) =>
      _send('PUT', path, body: body);

  Future<ApiResponse> patch(String path, {Object? body}) =>
      _send('PATCH', path, body: body);

  Future<ApiResponse> delete(String path, {Object? body}) =>
      _send('DELETE', path, body: body);

  Future<ApiResponse> _send(
    String method,
    String path, {
    Map<String, Object?>? query,
    Object? body,
  }) async {
    final response = await _request(method, path, query: query, body: body);
    final status = response.statusCode ?? 0;
    if (status >= 200 && status < 300) {
      return ApiResponse.parse(response.data, statusCode: status);
    }
    final failure = await _failureFor(path, response);
    if (failure is SessionExpiredException ||
        failure is InvalidApiKeyException) {
      await _onAuthFailure?.call(failure);
    }
    throw failure;
  }

  Future<Response<Object?>> _request(
    String method,
    String path, {
    Map<String, Object?>? query,
    Object? body,
  }) async {
    try {
      return await _dio.request<Object?>(
        path,
        queryParameters: query,
        data: body,
        options: Options(method: method, validateStatus: (_) => true),
      );
    } on DioException catch (error) {
      switch (error.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.sendTimeout:
        case DioExceptionType.receiveTimeout:
        case DioExceptionType.connectionError:
          throw NetworkException(
            'Could not reach the server (${error.type.name})',
          );
        case DioExceptionType.unknown:
          // A dropped connection (network switch, screen off) arrives as an
          // IOException, which Dio does not file as a connection error.
          if (error.error is IOException) {
            throw NetworkException(
              'Connection lost (${error.error.runtimeType})',
            );
          }
          rethrow;
        case DioExceptionType.badCertificate:
        case DioExceptionType.badResponse:
        case DioExceptionType.cancel:
        case DioExceptionType.transformTimeout:
          rethrow;
      }
    }
  }

  Future<ApiException> _failureFor(
    String path,
    Response<Object?> response,
  ) async {
    final status = response.statusCode ?? 0;
    final data = response.data;
    final message = switch (data) {
      {'message': final String message} => message,
      _ => 'Request failed ($status)',
    };
    return switch (status) {
      401 => await _unauthorized(path, message),
      403 => ForbiddenException(message),
      404 => NotFoundException(message),
      409 => ConflictException(message),
      422 => ValidationException(message, _fieldErrors(data)),
      429 => RateLimitedException(message, retryAfter: _retryAfter(response)),
      >= 500 => ServerException(message, statusCode: status),
      _ => UnexpectedResponseException(message, statusCode: status),
    };
  }

  /// The body does not say whether a 401 is the key or the token. Key-only
  /// routes settle it; for the rest, GET /candidate (key only) tells them apart.
  Future<ApiException> _unauthorized(String path, String message) async {
    final isLogin = path == loginPath;
    if (!isLogin && !routeNeedsToken(path)) {
      return InvalidApiKeyException(message);
    }
    if (!await _apiKeyIsValid()) return InvalidApiKeyException(message);
    return isLogin
        ? WrongCredentialsException(message)
        : SessionExpiredException(message);
  }

  Future<bool> _apiKeyIsValid() async {
    final response = await _request('GET', candidatePath);
    return switch (response.statusCode) {
      200 => true,
      401 => false,
      _ => throw await _failureFor(candidatePath, response),
    };
  }

  Map<String, List<String>> _fieldErrors(Object? data) {
    if (data case {'errors': final Map<String, Object?> errors}) {
      return {
        for (final MapEntry(:key, :value) in errors.entries)
          key: switch (value) {
            final List<Object?> messages => [
              for (final message in messages) '$message',
            ],
            _ => ['$value'],
          },
      };
    }
    return const {};
  }

  Duration? _retryAfter(Response<Object?> response) {
    final seconds = int.tryParse(response.headers.value('retry-after') ?? '');
    return seconds == null || seconds < 0 ? null : Duration(seconds: seconds);
  }
}
