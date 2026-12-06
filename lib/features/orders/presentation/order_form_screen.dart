import 'dart:async';

import 'package:field_orders/core/database/app_database.dart';
import 'package:field_orders/core/money.dart';
import 'package:field_orders/features/catalog/data/catalog_repository.dart';
import 'package:field_orders/features/orders/data/orders_repository.dart';
import 'package:field_orders/features/orders/data/sync_engine_provider.dart';
import 'package:field_orders/features/orders/domain/order_draft.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Creates an order, or edits the one at [localId].
class OrderFormScreen extends ConsumerWidget {
  const OrderFormScreen({this.localId, super.key});

  final String? localId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = localId;
    final detail = id == null ? null : ref.watch(orderDetailProvider(id));
    final customers = ref.watch(customersProvider);
    final products = ref.watch(activeProductsProvider);

    final Widget body;
    if (detail != null && detail.isLoading ||
        customers.isLoading ||
        products.isLoading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (detail?.value == null && id != null) {
      body = const Center(child: Text('Order not found.'));
    } else if (customers.value!.isEmpty || products.value!.isEmpty) {
      body = const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Customers and products are not on this device yet. '
            'Connect once to download them.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    } else {
      body = _OrderForm(
        initial: detail?.value,
        customers: customers.value!,
        products: products.value!,
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(id == null ? 'New order' : 'Edit order')),
      body: body,
    );
  }
}

class _ProductOption {
  const _ProductOption(this.uuid, this.name, this.price);

  final String uuid;
  final String name;
  final Money price;
}

class _ItemRow {
  _ItemRow({this.productUuid, int quantity = 1})
    : quantity = TextEditingController(text: '$quantity');

  String? productUuid;
  final TextEditingController quantity;
}

class _OrderForm extends ConsumerStatefulWidget {
  const _OrderForm({
    required this.initial,
    required this.customers,
    required this.products,
  });

  final OrderDetail? initial;
  final List<Customer> customers;
  final List<Product> products;

  @override
  ConsumerState<_OrderForm> createState() => _OrderFormState();
}

class _OrderFormState extends ConsumerState<_OrderForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _notes;
  late final List<_ItemRow> _rows;
  late final Map<String, _ProductOption> _options;
  String? _customerUuid;
  var _saving = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _notes = TextEditingController(text: initial?.order.notes);
    _customerUuid = initial?.order.customerUuid;
    _rows = [
      for (final item in initial?.items ?? const <OrderItem>[])
        _ItemRow(productUuid: item.productUuid, quantity: item.quantity),
      if (initial == null) _ItemRow(),
    ];
    _options = {
      // A product deactivated since the order was made still has to show up.
      for (final item in initial?.items ?? const <OrderItem>[])
        item.productUuid: _ProductOption(
          item.productUuid,
          item.productName,
          item.unitPrice,
        ),
      for (final product in widget.products)
        product.uuid: _ProductOption(product.uuid, product.name, product.price),
    };
  }

  @override
  void dispose() {
    _notes.dispose();
    for (final row in _rows) {
      row.quantity.dispose();
    }
    super.dispose();
  }

  Money get _estimatedTotal => _rows.fold(Money.zero, (sum, row) {
    final option = _options[row.productUuid];
    final quantity = int.tryParse(row.quantity.text);
    if (option == null || quantity == null) return sum;
    return sum + option.price.times(quantity);
  });

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final customer = widget.customers.firstWhere(
      (c) => c.uuid == _customerUuid,
    );
    final notes = _notes.text.trim();
    final draft = OrderDraft(
      customerUuid: customer.uuid,
      customerName: customer.name,
      notes: notes.isEmpty ? null : notes,
      items: [
        for (final row in _rows)
          DraftItem(
            productUuid: row.productUuid!,
            productName: _options[row.productUuid]!.name,
            unitPrice: _options[row.productUuid]!.price,
            quantity: int.parse(row.quantity.text),
          ),
      ],
    );

    setState(() => _saving = true);
    final repository = ref.read(ordersRepositoryProvider);
    final localId = widget.initial?.order.localId;
    if (localId == null) {
      await repository.createOrder(draft);
    } else {
      await repository.updateOrder(localId, draft);
    }
    // The order is already safe on the device; this only tries to send it.
    unawaited(ref.read(syncEngineProvider).sync());
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          DropdownButtonFormField<String>(
            initialValue: _customerUuid,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Customer'),
            items: [
              for (final customer in widget.customers)
                DropdownMenuItem(
                  value: customer.uuid,
                  child: Text(customer.name, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (value) => setState(() => _customerUuid = value),
            validator: (value) => value == null ? 'Choose a customer' : null,
          ),
          const SizedBox(height: 24),
          Text('Items', style: theme.textTheme.titleMedium),
          for (final (index, row) in _rows.indexed)
            Padding(
              key: ObjectKey(row),
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: row.productUuid,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Product'),
                      // The closed field has little room, so it shows the name
                      // only; the open menu adds the price under it.
                      selectedItemBuilder: (context) => [
                        for (final option in _options.values)
                          Text(option.name, overflow: TextOverflow.ellipsis),
                      ],
                      items: [
                        for (final option in _options.values)
                          DropdownMenuItem(
                            value: option.uuid,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  option.name,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  'R\$ ${option.price.toDecimalString()}',
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                      ],
                      onChanged: (value) =>
                          setState(() => row.productUuid = value),
                      validator: (value) =>
                          value == null ? 'Choose a product' : null,
                    ),
                  ),
                  SizedBox(
                    width: 80,
                    child: TextFormField(
                      controller: row.quantity,
                      decoration: const InputDecoration(labelText: 'Qty'),
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      onChanged: (_) => setState(() {}),
                      validator: (value) {
                        final quantity = int.tryParse(value ?? '');
                        if (quantity == null || quantity < 1) return 'Min 1';
                        return quantity > 9999 ? 'Max 9999' : null;
                      },
                    ),
                  ),
                  IconButton(
                    tooltip: 'Remove item',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: _rows.length == 1
                        ? null
                        : () => setState(() {
                            _rows.removeAt(index).quantity.dispose();
                          }),
                  ),
                ],
              ),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _rows.length >= 100
                  ? null
                  : () => setState(() => _rows.add(_ItemRow())),
              icon: const Icon(Icons.add),
              label: const Text('Add item'),
            ),
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _notes,
            decoration: const InputDecoration(labelText: 'Notes'),
            maxLines: 3,
            maxLength: 1000,
          ),
          const SizedBox(height: 16),
          Text(
            'Estimated total  R\$ ${_estimatedTotal.toDecimalString()}',
            style: theme.textTheme.titleMedium,
            textAlign: TextAlign.end,
          ),
          Text(
            'Prices come from this device. The server sets the final total.',
            style: theme.textTheme.bodySmall,
            textAlign: TextAlign.end,
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}
