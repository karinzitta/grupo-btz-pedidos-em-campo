import 'dart:async';

import 'package:dio/dio.dart';

import 'api_routes.dart';

typedef CredentialReader = FutureOr<String?> Function();

class AuthHeadersInterceptor extends Interceptor {
  AuthHeadersInterceptor({required this.apiKey, required this.token});

  final CredentialReader apiKey;
  final CredentialReader token;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final key = await apiKey();
    if (key != null) options.headers['X-Api-Key'] = key;

    if (routeNeedsToken(options.path)) {
      final bearer = await token();
      if (bearer != null) options.headers['Authorization'] = 'Bearer $bearer';
    }
    handler.next(options);
  }
}
