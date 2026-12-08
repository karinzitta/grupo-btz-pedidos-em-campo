import 'package:field_orders/core/network/api_exception.dart';
import 'package:field_orders/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

String describeApiError(BuildContext context, ApiException error) =>
    switch (error) {
      NetworkException() => context.l10n.ordersOffline,
      _ => error.message,
    };
