// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'catalog_repository.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(catalogRepository)
final catalogRepositoryProvider = CatalogRepositoryProvider._();

final class CatalogRepositoryProvider
    extends
        $FunctionalProvider<
          CatalogRepository,
          CatalogRepository,
          CatalogRepository
        >
    with $Provider<CatalogRepository> {
  CatalogRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'catalogRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$catalogRepositoryHash();

  @$internal
  @override
  $ProviderElement<CatalogRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  CatalogRepository create(Ref ref) {
    return catalogRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(CatalogRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<CatalogRepository>(value),
    );
  }
}

String _$catalogRepositoryHash() => r'a8a1ae25cc1569f861a33d52182d17a14d93e9d5';

/// Refreshes the cache once per signed-in session. It is watched from the app
/// root so it starts by itself. Offline is not a problem: the form keeps using
/// what is already cached, and the error stays in this provider's state.

@ProviderFor(catalogRefresh)
final catalogRefreshProvider = CatalogRefreshProvider._();

/// Refreshes the cache once per signed-in session. It is watched from the app
/// root so it starts by itself. Offline is not a problem: the form keeps using
/// what is already cached, and the error stays in this provider's state.

final class CatalogRefreshProvider
    extends $FunctionalProvider<AsyncValue<void>, void, FutureOr<void>>
    with $FutureModifier<void>, $FutureProvider<void> {
  /// Refreshes the cache once per signed-in session. It is watched from the app
  /// root so it starts by itself. Offline is not a problem: the form keeps using
  /// what is already cached, and the error stays in this provider's state.
  CatalogRefreshProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'catalogRefreshProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$catalogRefreshHash();

  @$internal
  @override
  $FutureProviderElement<void> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<void> create(Ref ref) {
    return catalogRefresh(ref);
  }
}

String _$catalogRefreshHash() => r'6aff50ddb5f879505cf66d1e3eb5bab1c7b509d0';
