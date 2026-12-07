import 'package:drift/drift.dart';
import 'package:field_orders/core/database/app_database.dart';
import 'package:field_orders/core/database/database_provider.dart';
import 'package:field_orders/core/database/enums.dart';
import 'package:field_orders/core/network/api_client.dart';
import 'package:field_orders/core/network/api_client_provider.dart';
import 'package:field_orders/core/network/api_exception.dart';
import 'package:field_orders/core/network/api_response.dart';
import 'package:field_orders/core/network/api_routes.dart';
import 'package:field_orders/core/storage/credential_store.dart';
import 'package:field_orders/features/auth/domain/app_user.dart';
import 'package:field_orders/features/auth/domain/pending_changes_exception.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'auth_repository.g.dart';

class AuthRepository {
  AuthRepository({required this._api, required this._store, required this._db});

  final ApiClient _api;
  final CredentialStore _store;
  final AppDatabase _db;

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
      await _prepareDatabaseFor(appUser);
      await _store.writeSession(token: token, user: appUser);
      return appUser;
    }
    throw UnexpectedResponseException(
      'Login response is missing the token or the user',
      statusCode: response.statusCode,
    );
  }

  /// Signing out keeps the local data so nothing pending is lost, which means
  /// the next login can be someone else. Their unsent changes would go out
  /// under the wrong session, and the server only lists a seller's own orders,
  /// so the previous user's orders must not stay on screen either.
  Future<void> _prepareDatabaseFor(AppUser user) async {
    final previous = await _store.readLastUser();
    if (previous == null || previous.uuid == user.uuid) return;

    final unsent = _db.orders.localId.count();
    final row =
        await (_db.selectOnly(_db.orders)
              ..addColumns([unsent])
              ..where(
                _db.orders.syncStatus.equalsValue(SyncStatus.synced).not(),
              ))
            .getSingle();
    if (row.read(unsent)! > 0) throw PendingChangesException(previous.email);

    await _db.delete(_db.orders).go();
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
  db: ref.watch(appDatabaseProvider),
);
