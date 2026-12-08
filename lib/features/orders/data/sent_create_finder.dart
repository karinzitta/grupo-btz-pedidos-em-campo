import 'package:field_orders/core/database/app_database.dart';
import 'package:field_orders/core/network/api_client.dart';
import 'package:field_orders/core/network/api_exception.dart';
import 'package:field_orders/core/network/api_response.dart';
import 'package:field_orders/core/network/api_routes.dart';

/// Finds an order that an earlier create may have left on the server. The API
/// has no idempotency key, so this is how a create whose answer was lost is
/// told apart from one that never arrived.
class SentCreateFinder {
  SentCreateFinder({required this._api, required this._db});

  /// The largest page the API serves.
  static const _maxPageSize = 100;

  /// How far the device clock may be ahead of the server's, when deciding
  /// whether an order on the server is older than the one being sent.
  static const _clockSkew = Duration(minutes: 10);

  final ApiClient _api;
  final AppDatabase _db;

  /// Looks for the order a previous, unanswered create may have made. The list
  /// is newest first, so it stops at the first order older than the local one.
  /// An order already linked to a local one is somebody else's.
  Future<Json?> find(Order order, Json sent) async {
    final earliest = order.createdAt.subtract(_clockSkew);
    final claimed = {
      for (final o in await _db.select(_db.orders).get()) ?o.serverUuid,
    };
    for (var page = 1; ; page++) {
      final response = await _api.get(
        ordersPath,
        query: {
          'page': page,
          'per_page': _maxPageSize,
          'customer_uuid': sent['customer_uuid'],
        },
      );
      for (final row in response.list) {
        if (DateTime.parse(row['created_at']! as String).isBefore(earliest)) {
          return null;
        }
        final uuid = row['uuid']! as String;
        if (claimed.contains(uuid) || !_sameNotes(row, sent)) continue;
        final Json detail;
        try {
          detail = (await _api.get('$ordersPath/$uuid')).object;
        } on NotFoundException {
          continue;
        }
        if (_sameItems(detail, sent)) return detail;
      }
      if (!(response.meta?.hasNextPage ?? false)) return null;
    }
  }

  bool _sameNotes(Json server, Json sent) =>
      ((server['notes'] as String?) ?? '').trim() ==
      ((sent['notes'] as String?) ?? '').trim();

  bool _sameItems(Json server, Json sent) {
    List<String> keys(List<Object?> items) => [
      for (final item in items.cast<Json>())
        '${item['product_uuid']}:${item['quantity']}',
    ]..sort();
    return keys(server['items'] as List<Object?>? ?? const []).join(',') ==
        keys(sent['items']! as List<Object?>).join(',');
  }
}
