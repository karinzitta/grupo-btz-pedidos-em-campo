import 'package:field_orders/core/network/api_client.dart';
import 'package:field_orders/core/network/api_client_provider.dart';
import 'package:field_orders/core/network/api_exception.dart';
import 'package:field_orders/core/network/api_response.dart';
import 'package:field_orders/core/network/api_routes.dart';
import 'package:field_orders/core/storage/credential_store.dart';
import 'package:field_orders/features/auth/domain/app_user.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'auth_repository.g.dart';

class AuthRepository {
  AuthRepository({required this._api, required this._store});

  final ApiClient _api;
  final CredentialStore _store;

  Future<AppUser> login(String email, String password) async {
    final response = await _api.post(
      loginPath,
      body: {'email': email, 'password': password},
    );
    if (response.object case {
      'access_token': final String token,
      'user': final Json user,
    }) {
      final appUser = AppUser.fromJson(user);
      await _store.writeSession(token: token, user: appUser);
      return appUser;
    }
    throw UnexpectedResponseException(
      'Login response is missing the token or the user',
      statusCode: response.statusCode,
    );
  }

  Future<AppUser> fetchCurrentUser() async {
    final response = await _api.get(mePath);
    final user = AppUser.fromJson(response.object);
    await _store.writeUser(user);
    return user;
  }

  Future<void> logout() async {
    try {
      await _api.post(logoutPath);
    } on ApiException {
      // Signing out must work offline; the token then lives on until it expires.
    }
    await _store.clearSession();
  }
}

@Riverpod(keepAlive: true)
AuthRepository authRepository(Ref ref) => AuthRepository(
  api: ref.watch(apiClientProvider),
  store: ref.watch(credentialStoreProvider),
);
