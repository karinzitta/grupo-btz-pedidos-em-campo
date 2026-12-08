import 'package:field_orders/core/widgets/section_label.dart';
import 'package:field_orders/features/orders/presentation/api_error_message.dart';
import 'package:field_orders/features/orders/presentation/order_card.dart';
import 'package:field_orders/features/orders/presentation/orders_list_notifier.dart';
import 'package:field_orders/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

class OrdersListView extends StatelessWidget {
  const OrdersListView({
    required this.list,
    required this.onRetryMore,
    super.key,
  });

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
              child: OrderCard(order: order),
            ),
          ],
        );
      },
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
            Text(describeApiError(context, list.error!)),
            TextButton(onPressed: onRetry, child: Text(context.l10n.tryAgain)),
          ],
        ),
      );
    }
    return const SizedBox(height: 96);
  }
}

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

String _dayLabel(BuildContext context, DateTime day, DateTime now) {
  if (_sameDay(day, now)) return context.l10n.today;
  if (_sameDay(day, now.subtract(const Duration(days: 1)))) {
    return context.l10n.yesterday;
  }
  return context.date(day);
}
