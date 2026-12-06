import 'package:field_orders/features/orders/domain/order_snapshot.dart';

class OrderConflict {
  const OrderConflict({required this.server, required this.canKeepMine});

  /// Null when the order no longer exists on the server.
  final OrderSnapshot? server;

  /// Sending the local change again would be accepted: the server order is
  /// still in the state the change expects, only newer.
  final bool canKeepMine;

  bool get serverDeleted => server == null;
}
