import 'package:field_orders/app.dart';
import 'package:field_orders/features/catalog/data/catalog_repository.dart';
import 'package:field_orders/features/orders/data/sync_engine_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final container = ProviderContainer();
  // Not started from a widget: it must not wait for a first frame.
  container.listen(catalogRefreshProvider, (_, _) {});
  container.listen(syncEngineProvider, (_, _) {});
  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const FieldOrdersApp(),
    ),
  );
}
