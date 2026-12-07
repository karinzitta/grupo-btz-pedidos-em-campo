import 'package:field_orders/core/config/app_info.dart';
import 'package:field_orders/core/l10n/locale_controller.dart';
import 'package:field_orders/core/router/app_router.dart';
import 'package:field_orders/core/theme/app_theme.dart';
import 'package:field_orders/l10n/l10n.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class FieldOrdersApp extends ConsumerWidget {
  const FieldOrdersApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: appName,
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      locale: ref.watch(localeControllerProvider),
      localizationsDelegates: localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      // Portuguese unless the device is set to English.
      localeResolutionCallback: (device, _) =>
          Locale(device?.languageCode == 'en' ? 'en' : 'pt'),
      routerConfig: ref.watch(routerProvider),
    );
  }
}
