import 'package:field_orders/core/database/enums.dart';
import 'package:field_orders/core/widgets/pill.dart';
import 'package:field_orders/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

class SyncStatusBadge extends StatelessWidget {
  const SyncStatusBadge({required this.status, super.key});

  final SyncStatus status;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final (icon, label, background, foreground) = switch (status) {
      SyncStatus.synced => (
        Icons.check_rounded,
        context.l10n.syncSynced,
        const Color(0xFFE3F2EA),
        const Color(0xFF1B6B47),
      ),
      SyncStatus.pending => (
        Icons.schedule,
        context.l10n.syncPending,
        colors.tertiaryContainer,
        colors.onTertiaryContainer,
      ),
      SyncStatus.conflict => (
        Icons.warning_amber_rounded,
        context.l10n.syncConflict,
        colors.errorContainer,
        colors.error,
      ),
    };
    return Pill(
      icon: icon,
      label: label,
      background: background,
      foreground: foreground,
    );
  }
}
