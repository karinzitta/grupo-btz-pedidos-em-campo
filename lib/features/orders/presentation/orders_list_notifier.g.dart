// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'orders_list_notifier.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The list reads from the local database; the server only feeds it, a page at
/// a time, when the user pulls to refresh or reaches the end.

@ProviderFor(OrdersList)
final ordersListProvider = OrdersListFamily._();

/// The list reads from the local database; the server only feeds it, a page at
/// a time, when the user pulls to refresh or reaches the end.
final class OrdersListProvider
    extends $NotifierProvider<OrdersList, OrdersListState> {
  /// The list reads from the local database; the server only feeds it, a page at
  /// a time, when the user pulls to refresh or reaches the end.
  OrdersListProvider._({
    required OrdersListFamily super.from,
    required OrderStatus? super.argument,
  }) : super(
         retry: null,
         name: r'ordersListProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$ordersListHash();

  @override
  String toString() {
    return r'ordersListProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  OrdersList create() => OrdersList();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(OrdersListState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<OrdersListState>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is OrdersListProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$ordersListHash() => r'fd888d318c4d7ee92da1deeea75c692486f63842';

/// The list reads from the local database; the server only feeds it, a page at
/// a time, when the user pulls to refresh or reaches the end.

final class OrdersListFamily extends $Family
    with
        $ClassFamilyOverride<
          OrdersList,
          OrdersListState,
          OrdersListState,
          OrdersListState,
          OrderStatus?
        > {
  OrdersListFamily._()
    : super(
        retry: null,
        name: r'ordersListProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The list reads from the local database; the server only feeds it, a page at
  /// a time, when the user pulls to refresh or reaches the end.

  OrdersListProvider call(OrderStatus? status) =>
      OrdersListProvider._(argument: status, from: this);

  @override
  String toString() => r'ordersListProvider';
}

/// The list reads from the local database; the server only feeds it, a page at
/// a time, when the user pulls to refresh or reaches the end.

abstract class _$OrdersList extends $Notifier<OrdersListState> {
  late final _$args = ref.$arg as OrderStatus?;
  OrderStatus? get status => _$args;

  OrdersListState build(OrderStatus? status);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<OrdersListState, OrdersListState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<OrdersListState, OrdersListState>,
              OrdersListState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}
