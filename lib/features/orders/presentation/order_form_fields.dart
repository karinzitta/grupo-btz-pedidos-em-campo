import 'package:field_orders/features/catalog/domain/catalog_entry.dart';
import 'package:field_orders/features/orders/presentation/order_form_item.dart';
import 'package:field_orders/l10n/l10n.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

const _quantityFieldWidth = 72.0;

class CustomerField extends StatelessWidget {
  const CustomerField({
    required this.customers,
    required this.value,
    required this.onChanged,
    super.key,
  });

  final List<CatalogCustomer> customers;
  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String>(
      initialValue: value,
      isExpanded: true,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      decoration: InputDecoration(labelText: context.l10n.customer),
      items: [
        for (final customer in customers)
          DropdownMenuItem(
            value: customer.uuid,
            child: Text(customer.name, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: onChanged,
      validator: (value) => value == null ? context.l10n.chooseCustomer : null,
    );
  }
}

class ProductField extends StatelessWidget {
  const ProductField({
    required this.row,
    required this.options,
    required this.onChanged,
    super.key,
  });

  final OrderItemRow row;
  final Map<String, ProductOption> options;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DropdownButtonFormField<String>(
      initialValue: row.productUuid,
      isExpanded: true,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      decoration: InputDecoration(labelText: context.l10n.product),
      // The closed field has little room, so it shows the name only;
      // the open menu adds the price under it.
      selectedItemBuilder: (context) => [
        for (final option in options.values)
          Text(option.name, overflow: TextOverflow.ellipsis),
      ],
      items: [
        for (final option in options.values)
          DropdownMenuItem(
            value: option.uuid,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(option.name, overflow: TextOverflow.ellipsis),
                Text(
                  context.money(option.price),
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
      ],
      onChanged: (value) {
        row.productUuid = value;
        onChanged();
      },
      validator: (value) => value == null ? context.l10n.chooseProduct : null,
    );
  }
}

class QuantityField extends StatelessWidget {
  const QuantityField({
    required this.controller,
    required this.onChanged,
    super.key,
  });

  final TextEditingController controller;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: _quantityFieldWidth,
      child: TextFormField(
        controller: controller,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        textAlign: TextAlign.center,
        decoration: InputDecoration(
          labelText: context.l10n.quantityShort,
          isDense: true,
          contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        ),
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        onChanged: (_) => onChanged(),
        validator: (value) {
          final quantity = int.tryParse(value ?? '');
          if (quantity == null || quantity < 1) {
            return context.l10n.quantityMin;
          }
          return quantity > maxItemQuantity
              ? context.l10n.quantityMax(maxItemQuantity)
              : null;
        },
      ),
    );
  }
}
