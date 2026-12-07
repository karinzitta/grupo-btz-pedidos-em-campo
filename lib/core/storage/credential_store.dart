import 'dart:convert';

import 'package:field_orders/core/network/api_response.dart';
import 'package:field_orders/features/auth/domain/app_user.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'credential_store.g.dart';

class CredentialStore {
  CredentialStore([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  static const _apiKey = 'api_key';
  static const _token = 'token';
  static const _user = 'user';
  static const _lastUser = 'last_user';

  final FlutterSecureStorage _storage;

  Future<String?> readApiKey() => _storage.read(key: _apiKey);

  Future<void> writeApiKey(String value) =>
      _storage.write(key: _apiKey, value: value);

  Future<String?> readToken() => _storage.read(key: _token);

  /// Kept next to the token so the app can open offline knowing the role.
  Future<AppUser?> readUser() async {
    final raw = await _storage.read(key: _user);
    if (raw == null) return null;
    return AppUser.fromJson(jsonDecode(raw) as Json);
  }

  /// Outlives the session: it says whose orders the local database holds.
  Future<AppUser?> readLastUser() async {
    final raw = await _storage.read(key: _lastUser);
    if (raw == null) return null;
    return AppUser.fromJson(jsonDecode(raw) as Json);
  }

  Future<void> writeSession({required String token, required AppUser user}) =>
      Future.wait([_storage.write(key: _token, value: token), writeUser(user)]);

  Future<void> writeUser(AppUser user) {
    final raw = jsonEncode(user.toJson());
    return Future.wait([
      _storage.write(key: _user, value: raw),
      _storage.write(key: _lastUser, value: raw),
    ]);
  }

  /// Signing out drops the token and the user, never the API key.
  Future<void> clearSession() =>
      Future.wait([_storage.delete(key: _token), _storage.delete(key: _user)]);
}

@Riverpod(keepAlive: true)
CredentialStore credentialStore(Ref ref) => CredentialStore();
