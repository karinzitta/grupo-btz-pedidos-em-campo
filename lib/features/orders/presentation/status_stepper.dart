import 'package:field_orders/core/database/enums.dart';
import 'package:field_orders/features/orders/presentation/order_status_label.dart';
import 'package:field_orders/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

class StatusStepper extends StatelessWidget {
  const StatusStepper({required this.current, super.key});

  final OrderStatus current;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final status in OrderStatus.values) ...[
              if (status.index > 0)
                _Connector(reached: status.index <= current.index),
              Expanded(
                child: _Step(
                  status: status,
                  reached: status.index <= current.index,
                  isCurrent: status == current,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({
    required this.status,
    required this.reached,
    required this.isCurrent,
  });

  final OrderStatus status;
  final bool reached;
  final bool isCurrent;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      spacing: 8,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: reached ? colors.primary : Colors.white,
            border: reached
                ? null
                : Border.all(color: const Color(0xFFC9CBD3), width: 2),
          ),
          child: SizedBox.square(
            dimension: 28,
            child: Center(
              child: reached && !isCurrent
                  ? Icon(Icons.check_rounded, size: 16, color: colors.onPrimary)
                  : Text(
                      '${status.index + 1}',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: reached
                            ? colors.onPrimary
                            : colors.onSurfaceVariant,
                      ),
                    ),
            ),
          ),
        ),
        Text(
          status.label(context.l10n),
          style: TextStyle(
            fontSize: 13,
            fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w500,
            color: reached ? colors.onSurface : colors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _Connector extends StatelessWidget {
  const _Connector({required this.reached});

  final bool reached;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      width: 40,
      child: Padding(
        padding: const EdgeInsets.only(top: 13),
        child: Divider(
          thickness: 2,
          color: reached ? colors.primary : colors.outlineVariant,
        ),
      ),
    );
  }
}
