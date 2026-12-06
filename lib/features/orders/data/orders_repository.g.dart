// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'orders_repository.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(orderDetail)
final orderDetailProvider = OrderDetailFamily._();

final class OrderDetailProvider
    extends
        $FunctionalProvider<
          AsyncValue<OrderDetail?>,
          OrderDetail?,
          Stream<OrderDetail?>
        >
    with $FutureModifier<OrderDetail?>, $StreamProvider<OrderDetail?> {
  OrderDetailProvider._({
    required OrderDetailFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'orderDetailProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$orderDetailHash();

  @override
  String toString() {
    return r'orderDetailProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<OrderDetail?> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<OrderDetail?> create(Ref ref) {
    final argument = this.argument as String;
    return orderDetail(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is OrderDetailProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$orderDetailHash() => r'8cf4f7c75c2388309352c5432709bdf19c4b96dc';

final class OrderDetailFamily extends $Family
    with $FunctionalFamilyOverride<Stream<OrderDetail?>, String> {
  OrderDetailFamily._()
    : super(
        retry: null,
        name: r'orderDetailProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  OrderDetailProvider call(String localId) =>
      OrderDetailProvider._(argument: localId, from: this);

  @override
  String toString() => r'orderDetailProvider';
}

@ProviderFor(orderConflict)
final orderConflictProvider = OrderConflictFamily._();

final class OrderConflictProvider
    extends
        $FunctionalProvider<
          AsyncValue<OrderConflict>,
          OrderConflict,
          FutureOr<OrderConflict>
        >
    with $FutureModifier<OrderConflict>, $FutureProvider<OrderConflict> {
  OrderConflictProvider._({
    required OrderConflictFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'orderConflictProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$orderConflictHash();

  @override
  String toString() {
    return r'orderConflictProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<OrderConflict> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<OrderConflict> create(Ref ref) {
    final argument = this.argument as String;
    return orderConflict(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is OrderConflictProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$orderConflictHash() => r'0f1768ea7a28ed1171bb0c38d00b8ac45de3d12d';

final class OrderConflictFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<OrderConflict>, String> {
  OrderConflictFamily._()
    : super(
        retry: null,
        name: r'orderConflictProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  OrderConflictProvider call(String localId) =>
      OrderConflictProvider._(argument: localId, from: this);

  @override
  String toString() => r'orderConflictProvider';
}

@ProviderFor(pendingOrders)
final pendingOrdersProvider = PendingOrdersProvider._();

final class PendingOrdersProvider
    extends $FunctionalProvider<AsyncValue<int>, int, Stream<int>>
    with $FutureModifier<int>, $StreamProvider<int> {
  PendingOrdersProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'pendingOrdersProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$pendingOrdersHash();

  @$internal
  @override
  $StreamProviderElement<int> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<int> create(Ref ref) {
    return pendingOrders(ref);
  }
}

String _$pendingOrdersHash() => r'1ac5faa025ee35f8fdf6c09cc3d60cde58a320ed';

@ProviderFor(ordersRepository)
final ordersRepositoryProvider = OrdersRepositoryProvider._();

final class OrdersRepositoryProvider
    extends
        $FunctionalProvider<
          OrdersRepository,
          OrdersRepository,
          OrdersRepository
        >
    with $Provider<OrdersRepository> {
  OrdersRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'ordersRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$ordersRepositoryHash();

  @$internal
  @override
  $ProviderElement<OrdersRepository> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  OrdersRepository create(Ref ref) {
    return ordersRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(OrdersRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<OrdersRepository>(value),
    );
  }
}

String _$ordersRepositoryHash() => r'27671d377c21df97b2cf55b73b6a45c07cb06010';
