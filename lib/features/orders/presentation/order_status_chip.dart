import 'package:field_orders/core/database/enums.dart';
import 'package:field_orders/core/widgets/pill.dart';
import 'package:field_orders/features/orders/presentation/order_status_label.dart';
import 'package:field_orders/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

class OrderStatusChip extends StatelessWidget {
  const OrderStatusChip({required this.status, super.key});

  final OrderStatus status;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final (background, foreground) = switch (status) {
      OrderStatus.draft => (
        colors.secondaryContainer,
        colors.onSecondaryContainer,
      ),
      OrderStatus.sent => (colors.primaryContainer, colors.primary),
      OrderStatus.invoiced => (
        const Color(0xFFEEE7FA),
        const Color(0xFF5B32A8),
      ),
    };
    return Pill(
      label: status.label(context.l10n),
      background: background,
      foreground: foreground,
    );
  }
}
