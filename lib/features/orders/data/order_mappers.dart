import 'package:field_orders/core/database/app_database.dart';
import 'package:field_orders/features/orders/domain/order_summary.dart';

extension OrderRowMapping on Order {
  OrderSummary toSummary() => OrderSummary(
    localId: localId,
    customerUuid: customerUuid,
    customerName: customerName,
    notes: notes,
    status: status,
    syncStatus: syncStatus,
    total: total,
    createdAt: createdAt,
  );
}

extension OrderItemRowMapping on OrderItem {
  OrderLine toLine() => OrderLine(
    productUuid: productUuid,
    productName: productName,
    quantity: quantity,
    unitPrice: unitPrice,
    total: total,
  );
}
