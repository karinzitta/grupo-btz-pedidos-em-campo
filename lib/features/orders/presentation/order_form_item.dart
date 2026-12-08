import 'package:field_orders/core/money.dart';
import 'package:material_ui/material_ui.dart';

// What the API accepts for one item.
const maxItemQuantity = 9999;

class ProductOption {
  const ProductOption(this.uuid, this.name, this.price);

  final String uuid;
  final String name;
  final Money price;
}

class OrderItemRow {
  OrderItemRow({this.productUuid, int quantity = 1})
    : quantity = TextEditingController(text: '$quantity');

  String? productUuid;
  final TextEditingController quantity;
}
