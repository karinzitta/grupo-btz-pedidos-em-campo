import 'package:field_orders/core/database/enums.dart';
import 'package:field_orders/core/money.dart';

/// An order as the screens show it.
class OrderSummary {
  const OrderSummary({
    required this.localId,
    required this.customerUuid,
    required this.customerName,
    this.notes,
    required this.status,
    required this.syncStatus,
    required this.total,
    required this.createdAt,
  });

  final String localId;
  final String customerUuid;
  final String customerName;
  final String? notes;
  final OrderStatus status;
  final SyncStatus syncStatus;
  final Money total;
  final DateTime createdAt;
}

class OrderLine {
  const OrderLine({
    required this.productUuid,
    required this.productName,
    required this.quantity,
    required this.unitPrice,
    required this.total,
  });

  final String productUuid;
  final String productName;
  final int quantity;
  final Money unitPrice;
  final Money total;
}

class OrderDetail {
  const OrderDetail({required this.order, required this.items});

  final OrderSummary order;
  final List<OrderLine> items;
}
