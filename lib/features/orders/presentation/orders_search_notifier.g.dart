// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'orders_search_notifier.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Lives apart from the list so typing does not rebuild it, which would sync
/// again on every keystroke.

@ProviderFor(OrdersSearch)
final ordersSearchProvider = OrdersSearchProvider._();

/// Lives apart from the list so typing does not rebuild it, which would sync
/// again on every keystroke.
final class OrdersSearchProvider
    extends $NotifierProvider<OrdersSearch, String> {
  /// Lives apart from the list so typing does not rebuild it, which would sync
  /// again on every keystroke.
  OrdersSearchProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'ordersSearchProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$ordersSearchHash();

  @$internal
  @override
  OrdersSearch create() => OrdersSearch();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(String value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<String>(value),
    );
  }
}

String _$ordersSearchHash() => r'b07b6dd2ac1a9bcabdafd6af33c28b41e9ad7ad7';

/// Lives apart from the list so typing does not rebuild it, which would sync
/// again on every keystroke.

abstract class _$OrdersSearch extends $Notifier<String> {
  String build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<String, String>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<String, String>,
              String,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
