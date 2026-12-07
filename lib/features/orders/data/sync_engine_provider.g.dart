// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sync_engine_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Wi-Fi or mobile data being on does not mean the internet is reachable. This
/// only says when to try; a failed request still counts as offline.

@ProviderFor(online)
final onlineProvider = OnlineProvider._();

/// Wi-Fi or mobile data being on does not mean the internet is reachable. This
/// only says when to try; a failed request still counts as offline.

final class OnlineProvider
    extends $FunctionalProvider<AsyncValue<bool>, bool, Stream<bool>>
    with $FutureModifier<bool>, $StreamProvider<bool> {
  /// Wi-Fi or mobile data being on does not mean the internet is reachable. This
  /// only says when to try; a failed request still counts as offline.
  OnlineProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'onlineProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$onlineHash();

  @$internal
  @override
  $StreamProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<bool> create(Ref ref) {
    return online(ref);
  }
}

String _$onlineHash() => r'22068c25078194fda76e96609c73f701754c460c';

/// What the offline strip shows. `online` only reports changes, so on its own
/// it would say nothing when the app starts without a connection.

@ProviderFor(connected)
final connectedProvider = ConnectedProvider._();

/// What the offline strip shows. `online` only reports changes, so on its own
/// it would say nothing when the app starts without a connection.

final class ConnectedProvider
    extends $FunctionalProvider<AsyncValue<bool>, bool, Stream<bool>>
    with $FutureModifier<bool>, $StreamProvider<bool> {
  /// What the offline strip shows. `online` only reports changes, so on its own
  /// it would say nothing when the app starts without a connection.
  ConnectedProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'connectedProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$connectedHash();

  @$internal
  @override
  $StreamProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<bool> create(Ref ref) {
    return connected(ref);
  }
}

String _$connectedHash() => r'c03c5d234aaa23482568ffba0fe463f50a20e27a';

/// Started from `main`, like the catalog refresh. It syncs when the network
/// comes back, when the app returns to the foreground and when the user signs
/// in again after the token expired. Writes and pull-to-refresh call `sync`
/// themselves.

@ProviderFor(syncEngine)
final syncEngineProvider = SyncEngineProvider._();

/// Started from `main`, like the catalog refresh. It syncs when the network
/// comes back, when the app returns to the foreground and when the user signs
/// in again after the token expired. Writes and pull-to-refresh call `sync`
/// themselves.

final class SyncEngineProvider
    extends $FunctionalProvider<SyncEngine, SyncEngine, SyncEngine>
    with $Provider<SyncEngine> {
  /// Started from `main`, like the catalog refresh. It syncs when the network
  /// comes back, when the app returns to the foreground and when the user signs
  /// in again after the token expired. Writes and pull-to-refresh call `sync`
  /// themselves.
  SyncEngineProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'syncEngineProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$syncEngineHash();

  @$internal
  @override
  $ProviderElement<SyncEngine> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  SyncEngine create(Ref ref) {
    return syncEngine(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SyncEngine value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SyncEngine>(value),
    );
  }
}

String _$syncEngineHash() => r'25c3e7dee2336538f139e8eefc1d129c9b90235a';
