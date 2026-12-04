import 'dart:async';

import 'package:field_orders/core/config/env.dart';
import 'package:field_orders/core/network/api_exception.dart';
import 'package:field_orders/core/storage/credential_store.dart';
import 'package:field_orders/features/auth/data/auth_repository.dart';
import 'package:field_orders/features/auth/domain/auth_state.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'auth_notifier.g.dart';

@Riverpod(keepAlive: true)
class Auth extends _$Auth {
  @override
  Future<AuthState> build() async {
    final store = ref.read(credentialStoreProvider);

    var apiKey = await store.readApiKey();
    if (apiKey == null && envApiKey.isNotEmpty) {
      apiKey = envApiKey;
      await store.writeApiKey(apiKey);
    }
    if (apiKey == null) return const NeedsApiKey();

    final user = await store.readUser();
    if (user == null || await store.readToken() == null) {
      return const SignedOut();
    }

    // Open with the stored user so it works offline; confirm the token later.
    unawaited(_refreshUser());
    return SignedIn(user);
  }

  Future<void> saveApiKey(String apiKey) async {
    final store = ref.read(credentialStoreProvider);
    await store.writeApiKey(apiKey.trim());
    // A token belongs to the key it was issued under, so start from a login.
    await store.clearSession();
    state = const AsyncData(SignedOut());
  }

  Future<void> login(String email, String password) async {
    final user = await ref.read(authRepositoryProvider).login(email, password);
    state = AsyncData(SignedIn(user));
  }

  Future<void> logout() async {
    await ref.read(authRepositoryProvider).logout();
    state = const AsyncData(SignedOut());
  }

  /// Called by the API client on a 401. Only the token goes; the database and
  /// the sync queue stay.
  Future<void> handleAuthFailure(ApiException failure) async {
    final current = state.value;
    switch (failure) {
      case SessionExpiredException() when current is SignedIn:
        await ref.read(credentialStoreProvider).clearSession();
        state = const AsyncData(SignedOut());
      case InvalidApiKeyException() when current is! NeedsApiKey:
        // The token stays until a new key is saved.
        state = const AsyncData(NeedsApiKey(rejected: true));
      default:
        break;
    }
  }

  Future<void> _refreshUser() async {
    try {
      final user = await ref.read(authRepositoryProvider).fetchCurrentUser();
      if (ref.mounted) state = AsyncData(SignedIn(user));
    } on ApiException {
      // Offline or server trouble: keep the stored user.
    }
  }
}
