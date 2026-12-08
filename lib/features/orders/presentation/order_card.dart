import 'package:field_orders/core/router/app_router.dart';
import 'package:field_orders/features/orders/domain/order_summary.dart';
import 'package:field_orders/features/orders/presentation/order_status_chip.dart';
import 'package:field_orders/features/orders/presentation/sync_status_badge.dart';
import 'package:field_orders/l10n/l10n.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class OrderCard extends StatelessWidget {
  const OrderCard({required this.order, super.key});

  final OrderSummary order;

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
