import 'package:field_orders/features/orders/presentation/order_form_fields.dart';
import 'package:field_orders/features/orders/presentation/order_form_item.dart';
import 'package:field_orders/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

class OrderItemCard extends StatelessWidget {
  const OrderItemCard({
    required this.row,
    required this.options,
    required this.onChanged,
    required this.onRemove,
    super.key,
  });

  final OrderItemRow row;
  final Map<String, ProductOption> options;
  final VoidCallback onChanged;
  final VoidCallback? onRemove;

  int? get _quantity => int.tryParse(row.quantity.text);

  void _step(int by) {
    row.quantity.text = '${((_quantity ?? 1) + by).clamp(1, maxItemQuantity)}';
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final option = options[row.productUuid];
    final quantity = _quantity;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            ProductField(row: row, options: options, onChanged: onChanged),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                IconButton(
                  tooltip: context.l10n.decreaseQuantity,
                  icon: const Icon(Icons.remove),
                  style: _stepStyle(theme),
                  onPressed: (quantity ?? 1) > 1 ? () => _step(-1) : null,
                ),
                QuantityField(controller: row.quantity, onChanged: onChanged),
                IconButton(
                  tooltip: context.l10n.increaseQuantity,
                  icon: const Icon(Icons.add),
                  style: _stepStyle(theme),
                  onPressed: (quantity ?? 1) < maxItemQuantity
                      ? () => _step(1)
                      : null,
                ),
                const Spacer(),
                if (option != null && quantity != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      context.money(option.price.times(quantity)),
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                IconButton(
                  tooltip: context.l10n.removeItem,
                  icon: const Icon(Icons.delete_outline),
                  onPressed: onRemove,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  ButtonStyle _stepStyle(ThemeData theme) => IconButton.styleFrom(
    minimumSize: const Size.square(44),
    foregroundColor: theme.colorScheme.onSurface,
    backgroundColor: theme.colorScheme.surface,
    side: BorderSide(color: theme.colorScheme.outlineVariant),
  );
}
