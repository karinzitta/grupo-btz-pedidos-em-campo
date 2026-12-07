// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'order_sync_queue.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(orderSyncQueue)
final orderSyncQueueProvider = OrderSyncQueueProvider._();

final class OrderSyncQueueProvider
    extends $FunctionalProvider<OrderSyncQueue, OrderSyncQueue, OrderSyncQueue>
    with $Provider<OrderSyncQueue> {
  OrderSyncQueueProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'orderSyncQueueProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$orderSyncQueueHash();

  @$internal
  @override
  $ProviderElement<OrderSyncQueue> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  OrderSyncQueue create(Ref ref) {
    return orderSyncQueue(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(OrderSyncQueue value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<OrderSyncQueue>(value),
    );
  }
}

String _$orderSyncQueueHash() => r'06b8f977a7db50f3ef3f233ae2e631dff1994ac3';
