import 'package:field_orders/features/orders/data/orders_repository.dart';
import 'package:field_orders/features/orders/data/sync_engine_provider.dart';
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

    final theme = Theme.of(context);
    final waiting = pending == 1
        ? '1 order waiting to sync'
        : '$pending orders waiting to sync';
    final message = switch ((offline, pending)) {
      (true, 0) => 'You are offline. Changes are saved on this device.',
      (true, _) => 'You are offline. $waiting.',
      _ => '$waiting.',
    };
    return Material(
      color: theme.colorScheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          spacing: 12,
          children: [
            Icon(
              offline ? Icons.cloud_off : Icons.sync,
              size: 20,
              color: theme.colorScheme.onSecondaryContainer,
            ),
            Expanded(
              child: Text(
                message,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSecondaryContainer,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
