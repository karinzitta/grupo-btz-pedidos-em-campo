import 'dart:async';

import 'package:field_orders/core/database/enums.dart';
import 'package:field_orders/core/network/api_exception.dart';
import 'package:field_orders/features/orders/data/orders_repository.dart';
import 'package:field_orders/features/orders/data/sync_engine_provider.dart';
import 'package:field_orders/features/orders/domain/order_summary.dart';
import 'package:field_orders/features/orders/presentation/orders_search_notifier.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'orders_list_notifier.g.dart';

class OrdersListState {
  const OrdersListState({
    this.orders,
    this.hasMore = false,
    this.fetching = false,
    this.error,
  });

  /// Null until the database has answered.
  final List<OrderSummary>? orders;
  final bool hasMore;
  final bool fetching;
  final ApiException? error;

  bool get isLoading {
    final orders = this.orders;
    return orders == null || (orders.isEmpty && fetching);
  }

  /// Nothing to show and the server could not help.
  bool get hasFailed => (orders?.isEmpty ?? false) && error != null;

  bool get isEmpty => (orders?.isEmpty ?? false) && !fetching && error == null;

  OrdersListState copyWith({
    List<OrderSummary>? orders,
    bool? hasMore,
    bool? fetching,
    ApiException? error,
    bool clearError = false,
  }) => OrdersListState(
    orders: orders ?? this.orders,
    hasMore: hasMore ?? this.hasMore,
    fetching: fetching ?? this.fetching,
    error: clearError ? null : (error ?? this.error),
  );
}

/// The list reads from the local database; the server only feeds it, a page at
/// a time, when the user pulls to refresh or reaches the end.
@riverpod
class OrdersList extends _$OrdersList {
  var _nextPage = 1;

  @override
  OrdersListState build(OrderStatus? status) {
    final repository = ref.watch(ordersRepositoryProvider);
    StreamSubscription<List<OrderSummary>>? subscription;
    void watch(String search) {
      subscription?.cancel();
      subscription = repository
          .watchOrders(status: status, search: search)
          .listen((orders) => state = state.copyWith(orders: orders));
    }

    watch(ref.read(ordersSearchProvider));
    ref.listen(ordersSearchProvider, (_, search) => watch(search));
    ref.onDispose(() => subscription?.cancel());
    // Not synchronously: a provider cannot change its state while it builds.
    unawaited(Future.microtask(refresh));
    return const OrdersListState();
  }

  /// Pushes local changes first, without waiting for them: the pull never
  /// overwrites an order that still has changes to send.
  Future<void> refresh() {
    unawaited(ref.read(syncEngineProvider).sync());
    return _fetch(1);
  }

  /// Called while scrolling, so it stays quiet after a failure; [retry] is the
  /// way out of that.
  Future<void> loadMore() async {
    if (state.hasMore && state.error == null) await _fetch(_nextPage);
  }

  Future<void> retry() => _fetch(_nextPage);

  Future<void> _fetch(int page) async {
    if (state.fetching) return;
    state = state.copyWith(fetching: true, clearError: true);
    try {
      final hasMore = await ref
          .read(ordersRepositoryProvider)
          .fetchPage(page, status: status);
      if (!ref.mounted) return;
      _nextPage = page + 1;
      state = state.copyWith(hasMore: hasMore);
    } on ApiException catch (error) {
      if (ref.mounted) state = state.copyWith(error: error);
    } finally {
      if (ref.mounted) state = state.copyWith(fetching: false);
    }
  }
}
