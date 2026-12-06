import 'package:field_orders/l10n/l10n.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// English unless a test says otherwise, so the expectations read the same as
/// the strings in `app_en.arb`.
Widget localizedApp({
  Widget? home,
  GoRouter? router,
  Locale locale = const Locale('en'),
}) {
  final delegates = localizationsDelegates;
  final locales = AppLocalizations.supportedLocales;
  return router == null
      ? MaterialApp(
          locale: locale,
          localizationsDelegates: delegates,
          supportedLocales: locales,
          home: home,
        )
      : MaterialApp.router(
          locale: locale,
          localizationsDelegates: delegates,
          supportedLocales: locales,
          routerConfig: router,
        );
}
