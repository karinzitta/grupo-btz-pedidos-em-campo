import 'package:field_orders/core/database/app_database.dart';
import 'package:field_orders/core/database/enums.dart';
import 'package:field_orders/core/network/api_exception.dart';
import 'package:field_orders/core/router/app_router.dart';
import 'package:field_orders/core/widgets/section_label.dart';
import 'package:field_orders/features/auth/presentation/user_menu_button.dart';
import 'package:field_orders/features/orders/presentation/order_status_chip.dart';
import 'package:field_orders/features/orders/presentation/order_status_label.dart';
import 'package:field_orders/features/orders/presentation/orders_list_notifier.dart';
import 'package:field_orders/features/orders/presentation/orders_search_notifier.dart';
import 'package:field_orders/features/orders/presentation/orders_skeleton.dart';
import 'package:field_orders/features/orders/presentation/sync_banner.dart';
import 'package:field_orders/features/orders/presentation/sync_status_badge.dart';
import 'package:field_orders/l10n/l10n.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class OrdersScreen extends ConsumerStatefulWidget {
  const OrdersScreen({super.key});

  @override
  ConsumerState<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends ConsumerState<OrdersScreen> {
  final _search = TextEditingController();
  OrderStatus? _filter;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final list = ref.watch(ordersListProvider(_filter));
    final notifier = ref.read(ordersListProvider(_filter).notifier);
    final search = ref.watch(ordersSearchProvider);

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(newOrderPath),
        icon: const Icon(Icons.add),
        label: Text(context.l10n.newOrder),
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      context.l10n.orders,
                      style: Theme.of(context).textTheme.headlineLarge,
                    ),
                  ),
                  const UserMenuButton(),
                ],
              ),
            ),
            const SyncBanner(),
            _SearchField(
              controller: _search,
              onChanged: ref.read(ordersSearchProvider.notifier).update,
            ),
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
                    search: search.trim(),
                    onRetry: notifier.refresh,
                    onRetryMore: notifier.retry,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller, required this.onChanged});

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: context.l10n.searchOrders,
          prefixIcon: const Icon(Icons.search),
          suffixIcon: ListenableBuilder(
            listenable: controller,
            builder: (context, _) => controller.text.isEmpty
                ? const SizedBox.shrink()
                : IconButton(
                    tooltip: context.l10n.clearSearch,
                    icon: const Icon(Icons.close),
                    onPressed: () {
                      controller.clear();
                      onChanged('');
                    },
                  ),
          ),
        ),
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
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
      child: Row(
        spacing: 8,
        children: [
          _FilterChip(
            label: context.l10n.filterAll,
            selected: selected == null,
            onSelected: () => onSelected(null),
          ),
          for (final status in OrderStatus.values)
            _FilterChip(
              label: status.label(context.l10n),
              selected: selected == status,
              onSelected: () => onSelected(status),
            ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ChoiceChip(
      label: Text(label),
      labelStyle: TextStyle(
        fontWeight: FontWeight.w600,
        color: selected ? colors.onSecondary : colors.onSurface,
      ),
      selected: selected,
      onSelected: (_) => onSelected(),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({
    required this.list,
    required this.filter,
    required this.search,
    required this.onRetry,
    required this.onRetryMore,
  });

  final OrdersListState list;
  final OrderStatus? filter;
  final String search;
  final Future<void> Function() onRetry;
  final Future<void> Function() onRetryMore;

  @override
  Widget build(BuildContext context) {
    if (list.isLoading) return const OrdersSkeleton();
    if (list.hasFailed) {
      return _FailedMessage(error: list.error!, onRetry: onRetry);
    }
    if (list.isEmpty) return _EmptyMessage(filter: filter, search: search);
    return _OrdersList(list: list, onRetryMore: onRetryMore);
  }
}

class _FailedMessage extends StatelessWidget {
  const _FailedMessage({required this.error, required this.onRetry});

  final ApiException error;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return _Message(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 16,
        children: [
          const _MessageIcon(Icons.cloud_off),
          Text(_describe(context, error), textAlign: TextAlign.center),
          FilledButton(
            onPressed: onRetry,
            style: FilledButton.styleFrom(minimumSize: const Size(160, 54)),
            child: Text(context.l10n.tryAgain),
          ),
        ],
      ),
    );
  }
}

class _EmptyMessage extends StatelessWidget {
  const _EmptyMessage({required this.filter, required this.search});

  final OrderStatus? filter;
  final String search;

  @override
  Widget build(BuildContext context) {
    return _Message(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 16,
        children: [
          const _MessageIcon(Icons.inbox_outlined),
          Text(
            textAlign: TextAlign.center,
            search.isNotEmpty
                ? context.l10n.noOrdersMatch(search)
                : filter == null
                ? context.l10n.noOrdersYet
                : context.l10n.noOrdersWithStatus(filter!.name),
          ),
        ],
      ),
    );
  }
}

class _OrdersList extends StatelessWidget {
  const _OrdersList({required this.list, required this.onRetryMore});

  final OrdersListState list;
  final Future<void> Function() onRetryMore;

  @override
  Widget build(BuildContext context) {
    final orders = list.orders!;
    final now = DateTime.now();
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      itemCount: orders.length + 1,
      itemBuilder: (context, index) {
        if (index == orders.length) {
          return _Footer(list: list, onRetry: onRetryMore);
        }
        final order = orders[index];
        final day = order.createdAt.toLocal();
        final startsDay =
            index == 0 || !_sameDay(orders[index - 1].createdAt.toLocal(), day);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (startsDay)
              Padding(
                padding: const EdgeInsets.only(top: 12, bottom: 10),
                child: SectionLabel(_dayLabel(context, day, now)),
              ),
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _OrderCard(order: order),
            ),
          ],
        );
      },
    );
  }
}

/// Scrollable so pull-to-refresh also works on the error and empty states.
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

class _MessageIcon extends StatelessWidget {
  const _MessageIcon(this.icon);

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return CircleAvatar(
      radius: 32,
      backgroundColor: colors.secondaryContainer,
      foregroundColor: colors.onSurfaceVariant,
      child: Icon(icon, size: 30),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(orderPath(order.localId)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 10,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                spacing: 12,
                children: [
                  Expanded(
                    child: Text(
                      order.customerName,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  Text(
                    context.money(order.total),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              Row(
                spacing: 8,
                children: [
                  OrderStatusChip(status: order.status),
                  Text(
                    context.time(order.createdAt.toLocal()),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const Spacer(),
                  SyncStatusBadge(status: order.syncStatus),
                ],
              ),
            ],
          ),
        ),
      ),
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
            Text(_describe(context, list.error!)),
            TextButton(onPressed: onRetry, child: Text(context.l10n.tryAgain)),
          ],
        ),
      );
    }
    return const SizedBox(height: 96);
  }
}

String _describe(BuildContext context, ApiException error) => switch (error) {
  NetworkException() => context.l10n.ordersOffline,
  _ => error.message,
};

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

String _dayLabel(BuildContext context, DateTime day, DateTime now) {
  if (_sameDay(day, now)) return context.l10n.today;
  if (_sameDay(day, now.subtract(const Duration(days: 1)))) {
    return context.l10n.yesterday;
  }
  return context.date(day);
}
