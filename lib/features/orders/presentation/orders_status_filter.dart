import 'package:field_orders/core/database/enums.dart';
import 'package:field_orders/features/orders/presentation/order_status_label.dart';
import 'package:field_orders/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

class OrdersStatusFilter extends StatelessWidget {
  const OrdersStatusFilter({
    required this.selected,
    required this.onSelected,
    super.key,
  });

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
