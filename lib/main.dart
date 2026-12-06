import 'package:field_orders/app.dart';
import 'package:field_orders/core/l10n/locale_controller.dart';
import 'package:field_orders/features/catalog/data/catalog_repository.dart';
import 'package:field_orders/features/orders/data/sync_engine_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(
        await SharedPreferences.getInstance(),
      ),
    ],
  );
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
