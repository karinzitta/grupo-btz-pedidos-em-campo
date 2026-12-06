import 'package:field_orders/core/database/app_database.dart';
import 'package:field_orders/core/database/enums.dart';
import 'package:field_orders/core/network/api_exception.dart';
import 'package:field_orders/core/router/app_router.dart';
import 'package:field_orders/features/auth/presentation/auth_notifier.dart';
import 'package:field_orders/features/orders/presentation/order_status_label.dart';
import 'package:field_orders/features/orders/presentation/orders_list_notifier.dart';
import 'package:field_orders/features/orders/presentation/sync_banner.dart';
import 'package:field_orders/features/orders/presentation/sync_status_badge.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class OrdersScreen extends ConsumerStatefulWidget {
  const OrdersScreen({super.key});

  @override
  ConsumerState<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends ConsumerState<OrdersScreen> {
  OrderStatus? _filter;

  @override
  Widget build(BuildContext context) {
    final list = ref.watch(ordersListProvider(_filter));
    final notifier = ref.read(ordersListProvider(_filter).notifier);

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(newOrderPath),
        icon: const Icon(Icons.add),
        label: const Text('New order'),
      ),
      appBar: AppBar(
        title: const Text('Orders'),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(authProvider.notifier).logout(),
          ),
        ],
      ),
      body: Column(
        children: [
          const SyncBanner(),
          _StatusFilter(
            selected: _filter,
            onSelected: (status) => setState(() => _filter = status),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: notifier.refresh,
              child: NotificationListener<ScrollNotification>(
                onNotification: (scroll) {
                  if (scroll.metrics.extentAfter < 300) notifier.loadMore();
                  return false;
                },
                child: _Body(
                  list: list,
                  filter: _filter,
                  onRetry: notifier.refresh,
                  onRetryMore: notifier.retry,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusFilter extends StatelessWidget {
  const _StatusFilter({required this.selected, required this.onSelected});

  final OrderStatus? selected;
  final ValueChanged<OrderStatus?> onSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        spacing: 8,
        children: [
          ChoiceChip(
            label: const Text('All'),
            selected: selected == null,
            onSelected: (_) => onSelected(null),
          ),
          for (final status in OrderStatus.values)
            ChoiceChip(
              label: Text(status.label),
              selected: selected == status,
              onSelected: (_) => onSelected(status),
            ),
        ],
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({
    required this.list,
    required this.filter,
    required this.onRetry,
    required this.onRetryMore,
  });

  final OrdersListState list;
  final OrderStatus? filter;
  final Future<void> Function() onRetry;
  final Future<void> Function() onRetryMore;

  @override
  Widget build(BuildContext context) {
    if (list.isLoading) {
      return const _Message(child: CircularProgressIndicator());
    }
    if (list.hasFailed) {
      return _Message(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_describe(list.error!)),
            const SizedBox(height: 16),
            FilledButton(onPressed: onRetry, child: const Text('Try again')),
          ],
        ),
      );
    }
    if (list.isEmpty) {
      return _Message(
        child: Text(
          filter == null
              ? 'No orders yet.'
              : 'No ${filter!.label.toLowerCase()} orders.',
        ),
      );
    }

    final orders = list.orders!;
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: orders.length + 1,
      itemBuilder: (context, index) => index < orders.length
          ? _OrderTile(order: orders[index])
          : _Footer(list: list, onRetry: onRetryMore),
    );
  }
}

/// Scrollable so pull-to-refresh also works on the loading, error and empty
/// states.
class _Message extends StatelessWidget {
  const _Message({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: SizedBox(
          height: constraints.maxHeight,
          child: Center(child: child),
        ),
      ),
    );
  }
}

class _OrderTile extends StatelessWidget {
  const _OrderTile({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final date = order.createdAt.toLocal();
    return ListTile(
      title: Text(order.customerName),
      isThreeLine: true,
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${order.status.label} · ${_formatDate(date)}'),
          const SizedBox(height: 2),
          SyncStatusBadge(status: order.syncStatus),
        ],
      ),
      trailing: Text('R\$ ${order.total.toDecimalString()}'),
      onTap: () => context.push(orderPath(order.localId)),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({required this.list, required this.onRetry});

  final OrdersListState list;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    if (list.fetching) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (list.error != null) {
      return Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          children: [
            Text(_describe(list.error!)),
            TextButton(onPressed: onRetry, child: const Text('Try again')),
          ],
        ),
      );
    }
    return const SizedBox(height: 16);
  }
}

String _describe(ApiException error) => switch (error) {
  NetworkException() => 'No connection. Showing what is saved on this device.',
  _ => error.message,
};

String _formatDate(DateTime date) {
  String two(int value) => value.toString().padLeft(2, '0');
  return '${date.year}-${two(date.month)}-${two(date.day)}';
}
