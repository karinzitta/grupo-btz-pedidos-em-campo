import 'package:field_orders/core/database/enums.dart';

extension OrderStatusLabel on OrderStatus {
  String get label => switch (this) {
    OrderStatus.draft => 'Draft',
    OrderStatus.sent => 'Sent',
    OrderStatus.invoiced => 'Invoiced',
  };
}
