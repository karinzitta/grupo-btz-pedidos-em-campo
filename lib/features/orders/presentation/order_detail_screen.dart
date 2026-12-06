import 'dart:async';

import 'package:field_orders/core/database/app_database.dart';
import 'package:field_orders/core/database/enums.dart';
import 'package:field_orders/core/network/api_exception.dart';
import 'package:field_orders/core/router/app_router.dart';
import 'package:field_orders/features/auth/domain/auth_state.dart';
import 'package:field_orders/features/auth/presentation/auth_notifier.dart';
import 'package:field_orders/features/orders/data/orders_repository.dart';
import 'package:field_orders/features/orders/data/sync_engine_provider.dart';
import 'package:field_orders/features/orders/presentation/order_status_label.dart';
import 'package:field_orders/features/orders/presentation/sync_status_badge.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class OrderDetailScreen extends ConsumerStatefulWidget {
  const OrderDetailScreen({required this.localId, super.key});

  final String localId;

  @override
  ConsumerState<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends ConsumerState<OrderDetailScreen> {
  ApiException? _refreshError;

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
  }

  Future<void> _refresh() async {
    try {
      await ref.read(ordersRepositoryProvider).fetchDetail(widget.localId);
      if (mounted) setState(() => _refreshError = null);
    } on ApiException catch (error) {
      if (mounted) setState(() => _refreshError = error);
    }
  }

  Future<void> _advance(OrderStatus next) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Mark as ${next.label.toLowerCase()}?'),
        content: Text(
          next == OrderStatus.sent
              ? 'A sent order can no longer be edited.'
              : 'An invoiced order is final.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('Mark as ${next.label.toLowerCase()}'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final repository = ref.read(ordersRepositoryProvider);
    await repository.changeStatus(widget.localId, next);
    unawaited(ref.read(syncEngineProvider).sync());
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = switch (ref.watch(authProvider).value) {
      SignedIn(:final user) => user.isAdmin,
      _ => false,
    };
    final detail = ref.watch(orderDetailProvider(widget.localId));
    final order = detail.value?.order;
    final items = detail.value?.items ?? const <OrderItem>[];
    // The list endpoint has no items, so editing waits for the detail fetch.
    final canEdit =
        order != null &&
        order.status == OrderStatus.draft &&
        order.syncStatus != SyncStatus.conflict &&
        items.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Order'),
        actions: [
          if (canEdit)
            IconButton(
              tooltip: 'Edit',
              icon: const Icon(Icons.edit),
              onPressed: () => context.push(editOrderPath(widget.localId)),
            ),
        ],
      ),
      body: switch (detail) {
        AsyncData(value: null) => const Center(child: Text('Order not found.')),
        AsyncData(:final value?) => RefreshIndicator(
          onRefresh: _refresh,
          child: _Content(
            order: value.order,
            items: value.items,
            refreshError: _refreshError,
            nextStatus: _nextStatus(value.order, isAdmin: isAdmin),
            onAdvance: _advance,
            onResolve: () => context.push(conflictPath(widget.localId)),
          ),
        ),
        AsyncError(:final error) => Center(child: Text('$error')),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

/// The only forward step the user may take, or null. A conflicted order waits
/// for its resolution first.
OrderStatus? _nextStatus(Order order, {required bool isAdmin}) {
  if (order.syncStatus == SyncStatus.conflict) return null;
  return switch (order.status) {
    OrderStatus.draft => OrderStatus.sent,
    OrderStatus.sent when isAdmin => OrderStatus.invoiced,
    _ => null,
  };
}

class _Content extends StatelessWidget {
  const _Content({
    required this.order,
    required this.items,
    required this.refreshError,
    required this.nextStatus,
    required this.onAdvance,
    required this.onResolve,
  });

  final Order order;
  final List<OrderItem> items;
  final ApiException? refreshError;
  final OrderStatus? nextStatus;
  final ValueChanged<OrderStatus> onAdvance;
  final VoidCallback onResolve;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final notes = order.notes;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        if (order.syncStatus == SyncStatus.conflict) ...[
          Card(
            color: theme.colorScheme.errorContainer,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 12,
                children: [
                  Text(
                    'The server has a different version of this order. '
                    'Your changes have not been sent.',
                    style: TextStyle(color: theme.colorScheme.onErrorContainer),
                  ),
                  FilledButton(
                    onPressed: onResolve,
                    child: const Text('Review the conflict'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],
        Text(order.customerName, style: theme.textTheme.titleLarge),
        const SizedBox(height: 4),
        Text(order.status.label),
        const SizedBox(height: 4),
        SyncStatusBadge(status: order.syncStatus),
        if (notes != null) ...[
          const SizedBox(height: 16),
          Text('Notes', style: theme.textTheme.labelLarge),
          Text(notes),
        ],
        const SizedBox(height: 16),
        Text('Items', style: theme.textTheme.titleMedium),
        if (items.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              refreshError == null
                  ? 'Loading items…'
                  : 'Items are not saved on this device yet. '
                        'Connect to load them.',
            ),
          ),
        for (final item in items)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(item.productName),
            subtitle: Text(
              '${item.quantity} × R\$ ${item.unitPrice.toDecimalString()}',
            ),
            trailing: Text('R\$ ${item.total.toDecimalString()}'),
          ),
        const Divider(),
        Align(
          alignment: Alignment.centerRight,
          child: Text(
            'Total  R\$ ${order.total.toDecimalString()}',
            style: theme.textTheme.titleMedium,
          ),
        ),
        if (nextStatus case final next?) ...[
          const SizedBox(height: 24),
          FilledButton(
            onPressed: () => onAdvance(next),
            child: Text('Mark as ${next.label.toLowerCase()}'),
          ),
        ],
      ],
    );
  }
}
