// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'orders_store.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(ordersStore)
final ordersStoreProvider = OrdersStoreProvider._();

final class OrdersStoreProvider
    extends $FunctionalProvider<OrdersStore, OrdersStore, OrdersStore>
    with $Provider<OrdersStore> {
  OrdersStoreProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'ordersStoreProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$ordersStoreHash();

  @$internal
  @override
  $ProviderElement<OrdersStore> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  OrdersStore create(Ref ref) {
    return ordersStore(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(OrdersStore value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<OrdersStore>(value),
    );
  }
}

String _$ordersStoreHash() => r'0cc8787669732d0b080a02b49438c3523c8ded14';
