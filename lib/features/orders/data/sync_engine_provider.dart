import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:field_orders/core/sync/sync_engine.dart';
import 'package:field_orders/features/auth/domain/auth_state.dart';
import 'package:field_orders/features/auth/presentation/auth_notifier.dart';
import 'package:field_orders/features/orders/data/orders_repository.dart';
import 'package:flutter/widgets.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'sync_engine_provider.g.dart';

/// Wi-Fi or mobile data being on does not mean the internet is reachable. This
/// only says when to try; a failed request still counts as offline.
@Riverpod(keepAlive: true)
Stream<bool> online(Ref ref) =>
    Connectivity().onConnectivityChanged.map(_hasNetwork);

/// What the offline strip shows. `online` only reports changes, so on its own
/// it would say nothing when the app starts without a connection.
@riverpod
Stream<bool> connected(Ref ref) async* {
  final connectivity = Connectivity();
  yield _hasNetwork(await connectivity.checkConnectivity());
  yield* connectivity.onConnectivityChanged.map(_hasNetwork);
}

bool _hasNetwork(List<ConnectivityResult> results) =>
    results.any((result) => result != ConnectivityResult.none);

/// Started from `main`, like the catalog refresh. It syncs when the network
/// comes back, when the app returns to the foreground and when the user signs
/// in again after the token expired. Writes and pull-to-refresh call `sync`
/// themselves.
@Riverpod(keepAlive: true)
SyncEngine syncEngine(Ref ref) {
  final repository = ref.watch(ordersRepositoryProvider);
  final engine = SyncEngine(
    drain: repository.syncPending,
    nextRetryAt: repository.nextRetryAt,
    clearBackoff: repository.clearBackoff,
    canSync: () => ref.read(authProvider).value is SignedIn,
  );

  final lifecycle = AppLifecycleListener(
    onResume: () => unawaited(engine.sync()),
  );
  ref.onDispose(() {
    lifecycle.dispose();
    engine.dispose();
  });

  // Signed out pauses the queue; signing in again resumes it.
  ref.listen(authProvider, (_, auth) {
    if (auth.value is SignedIn) unawaited(engine.sync());
  }, fireImmediately: true);
  ref.listen(onlineProvider, (_, online) {
    if (online.value ?? false) unawaited(engine.networkRestored());
  });
  return engine;
}
