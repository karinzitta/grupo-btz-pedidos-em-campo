import 'package:field_orders/core/money.dart';
import 'package:field_orders/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

export 'package:field_orders/l10n/app_localizations.dart';

const localizationsDelegates = <LocalizationsDelegate<dynamic>>[
  AppLocalizations.delegate,
  ...GlobalMaterialLocalizations.delegates,
];

extension L10nContext on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);

  String get _tag => Localizations.localeOf(this).toString();

  /// Always in reais; only the separators follow the language.
  String money(Money value) {
    final amount = NumberFormat.decimalPatternDigits(
      locale: _tag,
      decimalDigits: 2,
    ).format(value.cents / 100);
    return 'R\$ $amount';
  }

  String date(DateTime value) => DateFormat.yMMMd(_tag).format(value);

  String time(DateTime value) => DateFormat.Hm(_tag).format(value);

  String dateTime(DateTime value) =>
      DateFormat.yMd(_tag).add_Hm().format(value);
}
