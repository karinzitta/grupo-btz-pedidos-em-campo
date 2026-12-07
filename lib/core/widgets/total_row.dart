import 'package:field_orders/core/money.dart';
import 'package:field_orders/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

class TotalRow extends StatelessWidget {
  const TotalRow({
    required this.label,
    required this.amount,
    this.fontSize = 22,
    super.key,
  });

  final String label;
  final Money amount;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(
          label,
          style: theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const Spacer(),
        Text(
          context.money(amount),
          style: theme.textTheme.headlineSmall?.copyWith(
            fontSize: fontSize,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
