import 'package:field_orders/core/database/enums.dart';
import 'package:material_ui/material_ui.dart';

class SyncStatusBadge extends StatelessWidget {
  const SyncStatusBadge({required this.status, super.key});

  final SyncStatus status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (icon, label, color) = switch (status) {
      SyncStatus.synced => (
        Icons.cloud_done_outlined,
        'Synced',
        theme.colorScheme.onSurfaceVariant,
      ),
      SyncStatus.pending => (
        Icons.cloud_upload_outlined,
        'Pending',
        theme.colorScheme.tertiary,
      ),
      SyncStatus.conflict => (
        Icons.warning_amber_rounded,
        'Conflict',
        theme.colorScheme.error,
      ),
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        Icon(icon, size: 16, color: color),
        Text(label, style: theme.textTheme.labelMedium?.copyWith(color: color)),
      ],
    );
  }
}
