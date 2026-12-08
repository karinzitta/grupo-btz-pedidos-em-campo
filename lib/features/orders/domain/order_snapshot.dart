import 'package:field_orders/core/database/enums.dart';
import 'package:field_orders/core/money.dart';
import 'package:field_orders/core/network/api_response.dart';
import 'package:field_orders/features/orders/domain/order_summary.dart';

class SnapshotItem {
  const SnapshotItem({
    required this.name,
    required this.quantity,
    required this.unitPrice,
  });

  final String name;
  final int quantity;
  final Money unitPrice;
}

/// One side of a conflict: an order as the app has it, or as the server does.
class OrderSnapshot {
  const OrderSnapshot({
    required this.customerName,
    required this.status,
    required this.notes,
    required this.total,
    required this.items,
  });

  factory OrderSnapshot.fromJson(Json json) => OrderSnapshot(
    customerName: (json['customer']! as Json)['name']! as String,
    status: OrderStatus.values.byName(json['status']! as String),
    notes: json['notes'] as String?,
    total: Money.parse(json['total']! as String),
    items: [
      for (final item in (json['items']! as List<Object?>).cast<Json>())
        SnapshotItem(
          name: item['product_name']! as String,
          quantity: item['quantity']! as int,
          unitPrice: Money.parse(item['unit_price']! as String),
        ),
    ],
  );

  factory OrderSnapshot.fromLocal(OrderSummary order, List<OrderLine> items) =>
      OrderSnapshot(
        customerName: order.customerName,
        status: order.status,
        notes: order.notes,
        total: order.total,
        items: [
          for (final item in items)
            SnapshotItem(
              name: item.productName,
              quantity: item.quantity,
              unitPrice: item.unitPrice,
            ),
        ],
      );

  final String customerName;
  final OrderStatus status;
  final String? notes;
  final Money total;
  final List<SnapshotItem> items;
}
