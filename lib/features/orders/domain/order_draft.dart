import 'package:field_orders/core/money.dart';
import 'package:field_orders/core/network/api_response.dart';

class DraftItem {
  const DraftItem({
    required this.productUuid,
    required this.productName,
    required this.unitPrice,
    required this.quantity,
  });

  final String productUuid;
  final String productName;
  final Money unitPrice;
  final int quantity;

  Money get total => unitPrice.times(quantity);
}

/// What the seller typed in the form: the same fields the API takes on
/// POST and PUT.
class OrderDraft {
  const OrderDraft({
    required this.customerUuid,
    required this.customerName,
    required this.items,
    this.notes,
  });

  final String customerUuid;
  final String customerName;
  final String? notes;
  final List<DraftItem> items;

  /// Prices come from the local catalog, so this can differ from the total the
  /// server computes. The server's value replaces it after the sync.
  Money get total => items.fold(Money.zero, (sum, item) => sum + item.total);

  Json toPayload() => {
    'customer_uuid': customerUuid,
    'notes': notes,
    'items': [
      for (final item in items)
        {'product_uuid': item.productUuid, 'quantity': item.quantity},
    ],
  };
}
