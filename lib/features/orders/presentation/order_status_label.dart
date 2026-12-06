import 'package:field_orders/core/database/enums.dart';
import 'package:field_orders/l10n/l10n.dart';

extension OrderStatusLabel on OrderStatus {
  String label(AppLocalizations l10n) => switch (this) {
    OrderStatus.draft => l10n.statusDraft,
    OrderStatus.sent => l10n.statusSent,
    OrderStatus.invoiced => l10n.statusInvoiced,
  };
}
