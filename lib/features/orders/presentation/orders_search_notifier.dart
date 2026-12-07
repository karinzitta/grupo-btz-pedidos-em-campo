import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'orders_search_notifier.g.dart';

/// Lives apart from the list so typing does not rebuild it, which would sync
/// again on every keystroke.
@riverpod
class OrdersSearch extends _$OrdersSearch {
  @override
  String build() => '';

  void update(String query) => state = query;
}
