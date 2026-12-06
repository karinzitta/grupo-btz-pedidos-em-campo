import 'package:field_orders/features/orders/data/orders_repository.dart';
import 'package:field_orders/features/orders/data/sync_engine_provider.dart';
import 'package:field_orders/l10n/l10n.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Shown only while there is something to say: no connection, or changes
/// still on their way to the server.
class SyncBanner extends ConsumerWidget {
  const SyncBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Until the first answer, assume the best rather than flash a warning.
    final offline = !(ref.watch(connectedProvider).value ?? true);
    final pending = ref.watch(pendingOrdersProvider).value ?? 0;
    if (!offline && pending == 0) return const SizedBox.shrink();

    final colors = Theme.of(context).colorScheme;
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final (title, detail) = switch ((offline, pending)) {
      (true, 0) => (l10n.offlineTitle, l10n.offlineSaved),
      (true, _) => (l10n.offlineTitle, l10n.offlineOrdersWaiting(pending)),
      _ => (l10n.ordersWaitingSync(pending), null),
    };
    final background = offline ? colors.secondary : colors.primaryContainer;
    final foreground = offline ? colors.onSecondary : colors.primary;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            spacing: 12,
            children: [
              Icon(offline ? Icons.cloud_off : Icons.sync, color: foreground),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: foreground,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (detail != null)
                      Text(
                        detail,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: foreground.withValues(alpha: 0.8),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
