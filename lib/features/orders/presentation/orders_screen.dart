import 'package:field_orders/core/database/enums.dart';
import 'package:field_orders/core/router/app_router.dart';
import 'package:field_orders/features/auth/presentation/user_menu_button.dart';
import 'package:field_orders/features/orders/presentation/orders_body.dart';
import 'package:field_orders/features/orders/presentation/orders_list_notifier.dart';
import 'package:field_orders/features/orders/presentation/orders_search_field.dart';
import 'package:field_orders/features/orders/presentation/orders_search_notifier.dart';
import 'package:field_orders/features/orders/presentation/orders_status_filter.dart';
import 'package:field_orders/features/orders/presentation/sync_banner.dart';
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
            OrdersSearchField(
              controller: _search,
              onChanged: ref.read(ordersSearchProvider.notifier).update,
            ),
            OrdersStatusFilter(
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
                  child: OrdersBody(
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
