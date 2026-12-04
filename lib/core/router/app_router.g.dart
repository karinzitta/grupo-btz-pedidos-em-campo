// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_router.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Where the user belongs is decided in one place, from the auth state alone.
/// Signing out or losing the session only changes that state; the database and
/// the sync queue are not touched.

@ProviderFor(router)
final routerProvider = RouterProvider._();

/// Where the user belongs is decided in one place, from the auth state alone.
/// Signing out or losing the session only changes that state; the database and
/// the sync queue are not touched.

final class RouterProvider
    extends $FunctionalProvider<GoRouter, GoRouter, GoRouter>
    with $Provider<GoRouter> {
  /// Where the user belongs is decided in one place, from the auth state alone.
  /// Signing out or losing the session only changes that state; the database and
  /// the sync queue are not touched.
  RouterProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'routerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$routerHash();

  @$internal
  @override
  $ProviderElement<GoRouter> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  GoRouter create(Ref ref) {
    return router(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(GoRouter value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<GoRouter>(value),
    );
  }
}

String _$routerHash() => r'0f18205101442872be0d7f0c0d24c4e848a36679';
