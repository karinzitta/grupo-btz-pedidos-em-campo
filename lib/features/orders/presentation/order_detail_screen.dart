import 'dart:async';

import 'package:field_orders/core/database/enums.dart';
import 'package:field_orders/core/money.dart';
import 'package:field_orders/core/network/api_exception.dart';
import 'package:field_orders/core/router/app_router.dart';
import 'package:field_orders/core/widgets/action_bar.dart';
import 'package:field_orders/core/widgets/section_label.dart';
import 'package:field_orders/core/widgets/total_row.dart';
import 'package:field_orders/features/auth/domain/auth_state.dart';
import 'package:field_orders/features/auth/presentation/auth_notifier.dart';
import 'package:field_orders/features/orders/data/orders_repository.dart';
import 'package:field_orders/features/orders/domain/order_summary.dart';
import 'package:field_orders/features/orders/data/sync_engine_provider.dart';
import 'package:field_orders/features/orders/presentation/status_stepper.dart';
import 'package:field_orders/features/orders/presentation/sync_status_badge.dart';
import 'package:field_orders/l10n/l10n.dart';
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
        title: Text(context.l10n.markAsTitle(next.name)),
        content: Text(context.l10n.markAsConsequence(next.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.l10n.markAs(next.name)),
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
    final items = detail.value?.items ?? const <OrderLine>[];
    // The list endpoint has no items, so editing waits for the detail fetch.
    final canEdit =
        order != null &&
        order.status == OrderStatus.draft &&
        order.syncStatus != SyncStatus.conflict &&
        items.isNotEmpty;

    final nextStatus = order == null
        ? null
        : _nextStatus(order, isAdmin: isAdmin);

    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.order),
        actions: [
          if (canEdit)
            IconButton(
              tooltip: context.l10n.edit,
              icon: const Icon(Icons.edit),
              onPressed: () => context.push(editOrderPath(widget.localId)),
            ),
        ],
      ),
      body: switch (detail) {
        AsyncData(value: null) => Center(
          child: Text(context.l10n.orderNotFound),
        ),
        AsyncData(:final value?) => RefreshIndicator(
          onRefresh: _refresh,
          child: _Content(
            order: value.order,
            items: value.items,
            refreshError: _refreshError,
            onResolve: () => context.push(conflictPath(widget.localId)),
          ),
        ),
        AsyncError() => _LoadFailure(
          onRetry: () => ref.invalidate(orderDetailProvider(widget.localId)),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
      bottomNavigationBar: nextStatus == null
          ? null
          : _StatusAction(
              next: nextStatus,
              onAdvance: () => _advance(nextStatus),
            ),
    );
  }
}

/// The only forward step the user may take, or null. A conflicted order waits
/// for its resolution first.
OrderStatus? _nextStatus(OrderSummary order, {required bool isAdmin}) {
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
    required this.onResolve,
  });

  final OrderSummary order;
  final List<OrderLine> items;
  final ApiException? refreshError;
  final VoidCallback onResolve;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final notes = order.notes;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      children: [
        if (order.syncStatus == SyncStatus.conflict) ...[
          _ConflictNotice(onResolve: onResolve),
          const SizedBox(height: 20),
        ],
        Text(order.customerName, style: theme.textTheme.headlineSmall),
        const SizedBox(height: 10),
        Row(
          spacing: 8,
          children: [
            Text(
              context.l10n.createdAt(
                context.dateTime(order.createdAt.toLocal()),
              ),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            SyncStatusBadge(status: order.syncStatus),
          ],
        ),
        const SizedBox(height: 20),
        StatusStepper(current: order.status),
        const SizedBox(height: 20),
        SectionLabel(context.l10n.items),
        const SizedBox(height: 10),
        _ItemsCard(
          items: items,
          total: order.total,
          loadFailed: refreshError != null,
        ),
        if (notes != null) ...[
          const SizedBox(height: 20),
          SectionLabel(context.l10n.notes),
          const SizedBox(height: 6),
          Text(notes, style: theme.textTheme.bodyLarge),
        ],
      ],
    );
  }
}

class _LoadFailure extends StatelessWidget {
  const _LoadFailure({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 16,
        children: [
          Text(context.l10n.orderLoadFailed),
          FilledButton(onPressed: onRetry, child: Text(context.l10n.tryAgain)),
        ],
      ),
    );
  }
}

class _StatusAction extends StatelessWidget {
  const _StatusAction({required this.next, required this.onAdvance});

  final OrderStatus next;
  final VoidCallback onAdvance;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ActionBar(
      children: [
        FilledButton(
          onPressed: onAdvance,
          child: Text(context.l10n.markAs(next.name)),
        ),
        Text(
          context.l10n.markAsConsequence(next.name),
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _ItemsCard extends StatelessWidget {
  const _ItemsCard({
    required this.items,
    required this.total,
    required this.loadFailed,
  });

  final List<OrderLine> items;
  final Money total;
  final bool loadFailed;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          children: [
            if (items.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  loadFailed
                      ? context.l10n.itemsNotSaved
                      : context.l10n.itemsLoading,
                ),
              ),
            for (final item in items) ...[
              _ItemRow(item: item),
              const Divider(),
            ],
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: TotalRow(
                label: context.l10n.total,
                amount: total,
                fontSize: 24,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConflictNotice extends StatelessWidget {
  const _ConflictNotice({required this.onResolve});

  final VoidCallback onResolve;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.errorContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 14,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                Icon(Icons.warning_amber_rounded, color: colors.error),
                Expanded(
                  child: Text(
                    context.l10n.conflictNotice,
                    style: TextStyle(color: colors.onErrorContainer),
                  ),
                ),
              ],
            ),
            FilledButton(
              onPressed: onResolve,
              style: FilledButton.styleFrom(backgroundColor: colors.error),
              child: Text(context.l10n.reviewConflict),
            ),
          ],
        ),
      ),
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({required this.item});

  final OrderLine item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const figures = [FontFeature.tabularFigures()];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        spacing: 12,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(item.productName, style: theme.textTheme.titleSmall),
                Text(
                  '${item.quantity} × ${context.money(item.unitPrice)}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontFeatures: figures,
                  ),
                ),
              ],
            ),
          ),
          Text(
            context.money(item.total),
            style: theme.textTheme.titleSmall?.copyWith(fontFeatures: figures),
          ),
        ],
      ),
    );
  }
}
