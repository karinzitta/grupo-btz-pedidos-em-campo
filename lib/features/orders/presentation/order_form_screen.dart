import 'dart:async';

import 'package:field_orders/core/database/app_database.dart';
import 'package:field_orders/core/money.dart';
import 'package:field_orders/core/widgets/action_bar.dart';
import 'package:field_orders/core/widgets/section_label.dart';
import 'package:field_orders/features/catalog/data/catalog_repository.dart';
import 'package:field_orders/features/orders/data/orders_repository.dart';
import 'package:field_orders/features/orders/data/sync_engine_provider.dart';
import 'package:field_orders/features/orders/domain/order_draft.dart';
import 'package:field_orders/l10n/l10n.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

// What the API accepts in one order.
const _maxItems = 100;
const _maxNotesLength = 1000;
const _maxQuantity = 9999;

const _quantityFieldWidth = 72.0;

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
      body = Center(child: Text(context.l10n.orderNotFound));
    } else if (customers.value!.isEmpty || products.value!.isEmpty) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(context.l10n.catalogMissing, textAlign: TextAlign.center),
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
      appBar: AppBar(
        title: Text(
          id == null ? context.l10n.newOrder : context.l10n.editOrder,
        ),
      ),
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
  var _saveFailed = false;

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

    setState(() {
      _saving = true;
      _saveFailed = false;
    });
    final repository = ref.read(ordersRepositoryProvider);
    final localId = widget.initial?.order.localId;
    try {
      if (localId == null) {
        await repository.createOrder(draft);
      } else {
        await repository.updateOrder(localId, draft);
      }
    } on Object {
      if (mounted) {
        setState(() {
          _saving = false;
          _saveFailed = true;
        });
      }
      return;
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
      child: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              children: [
                _CustomerField(
                  customers: widget.customers,
                  value: _customerUuid,
                  onChanged: (value) => setState(() => _customerUuid = value),
                ),
                const SizedBox(height: 24),
                SectionLabel(context.l10n.items),
                const SizedBox(height: 10),
                for (final (index, row) in _rows.indexed)
                  Padding(
                    key: ObjectKey(row),
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _ItemCard(
                      row: row,
                      options: _options,
                      onChanged: () => setState(() {}),
                      onRemove: _rows.length == 1
                          ? null
                          : () => setState(() {
                              _rows.removeAt(index).quantity.dispose();
                            }),
                    ),
                  ),
                OutlinedButton.icon(
                  onPressed: _rows.length >= _maxItems
                      ? null
                      : () => setState(() => _rows.add(_ItemRow())),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    foregroundColor: theme.colorScheme.primary,
                  ),
                  icon: const Icon(Icons.add),
                  label: Text(context.l10n.addItem),
                ),
                const SizedBox(height: 24),
                TextFormField(
                  controller: _notes,
                  decoration: InputDecoration(labelText: context.l10n.notes),
                  maxLines: 3,
                  maxLength: _maxNotesLength,
                ),
              ],
            ),
          ),
          ActionBar(
            children: [
              _TotalRow(_estimatedTotal),
              Text(
                context.l10n.pricesNote,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if (_saveFailed)
                Text(
                  context.l10n.saveFailed,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: Text(context.l10n.save),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ItemCard extends StatelessWidget {
  const _ItemCard({
    required this.row,
    required this.options,
    required this.onChanged,
    required this.onRemove,
  });

  final _ItemRow row;
  final Map<String, _ProductOption> options;
  final VoidCallback onChanged;
  final VoidCallback? onRemove;

  int? get _quantity => int.tryParse(row.quantity.text);

  void _step(int by) {
    row.quantity.text = '${((_quantity ?? 1) + by).clamp(1, _maxQuantity)}';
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
            _ProductField(row: row, options: options, onChanged: onChanged),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                IconButton(
                  tooltip: context.l10n.decreaseQuantity,
                  icon: const Icon(Icons.remove),
                  style: _stepStyle(theme),
                  onPressed: (quantity ?? 1) > 1 ? () => _step(-1) : null,
                ),
                _QuantityField(controller: row.quantity, onChanged: onChanged),
                IconButton(
                  tooltip: context.l10n.increaseQuantity,
                  icon: const Icon(Icons.add),
                  style: _stepStyle(theme),
                  onPressed: (quantity ?? 1) < _maxQuantity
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

class _CustomerField extends StatelessWidget {
  const _CustomerField({
    required this.customers,
    required this.value,
    required this.onChanged,
  });

  final List<Customer> customers;
  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String>(
      initialValue: value,
      isExpanded: true,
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

class _TotalRow extends StatelessWidget {
  const _TotalRow(this.total);

  final Money total;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(
          context.l10n.estimatedTotal,
          style: theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const Spacer(),
        Text(
          context.money(total),
          style: theme.textTheme.headlineSmall?.copyWith(
            fontSize: 22,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _ProductField extends StatelessWidget {
  const _ProductField({
    required this.row,
    required this.options,
    required this.onChanged,
  });

  final _ItemRow row;
  final Map<String, _ProductOption> options;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DropdownButtonFormField<String>(
      initialValue: row.productUuid,
      isExpanded: true,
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

class _QuantityField extends StatelessWidget {
  const _QuantityField({required this.controller, required this.onChanged});

  final TextEditingController controller;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: _quantityFieldWidth,
      child: TextFormField(
        controller: controller,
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
          return quantity > _maxQuantity
              ? context.l10n.quantityMax(_maxQuantity)
              : null;
        },
      ),
    );
  }
}
