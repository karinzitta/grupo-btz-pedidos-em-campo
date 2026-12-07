import 'dart:async';

import 'package:field_orders/core/network/api_exception.dart';
import 'package:field_orders/core/widgets/action_bar.dart';
import 'package:field_orders/features/orders/data/conflict_resolver.dart';
import 'package:field_orders/features/orders/data/orders_repository.dart';
import 'package:field_orders/features/orders/data/sync_engine_provider.dart';
import 'package:field_orders/features/orders/domain/order_conflict.dart';
import 'package:field_orders/features/orders/domain/order_snapshot.dart';
import 'package:field_orders/features/orders/presentation/order_status_label.dart';
import 'package:field_orders/l10n/l10n.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class ConflictScreen extends ConsumerWidget {
  const ConflictScreen({required this.localId, super.key});

  final String localId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final local = ref.watch(orderDetailProvider(localId)).value;
    final conflict = ref.watch(orderConflictProvider(localId));

    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.resolveConflict)),
      body: switch (conflict) {
        AsyncData(:final value) when local != null => _Content(
          localId: localId,
          mine: OrderSnapshot.fromLocal(local.order, local.items),
          conflict: value,
        ),
        AsyncError(:final error) => _Failure(
          error: error,
          onRetry: () => ref.invalidate(orderConflictProvider(localId)),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _Failure extends StatelessWidget {
  const _Failure({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 16,
          children: [
            Text(switch (error) {
              NetworkException() => context.l10n.conflictOffline,
              ApiException(:final message) => message,
              _ => '$error',
            }, textAlign: TextAlign.center),
            FilledButton(
              onPressed: onRetry,
              child: Text(context.l10n.tryAgain),
            ),
          ],
        ),
      ),
    );
  }
}

class _Content extends ConsumerWidget {
  const _Content({
    required this.localId,
    required this.mine,
    required this.conflict,
  });

  final String localId;
  final OrderSnapshot mine;
  final OrderConflict conflict;

  Future<void> _keepMine(BuildContext context, WidgetRef ref) async {
    await ref.read(conflictResolverProvider).keepMine(localId);
    unawaited(ref.read(syncEngineProvider).sync());
    if (context.mounted) context.pop();
  }

  Future<void> _useServer(BuildContext context, WidgetRef ref) async {
    final confirmed = await _confirm(
      context,
      title: context.l10n.useServerTitle,
      message: context.l10n.useServerMessage,
      action: context.l10n.useServerAction,
    );
    if (confirmed != true || !context.mounted) return;
    await ref.read(conflictResolverProvider).useServer(localId);
    if (context.mounted) context.pop();
  }

  Future<void> _discard(BuildContext context, WidgetRef ref) async {
    final confirmed = await _confirm(
      context,
      title: context.l10n.discardTitle,
      message: context.l10n.discardMessage,
      action: context.l10n.discardAction,
    );
    if (confirmed != true || !context.mounted) return;
    await ref.read(conflictResolverProvider).discard(localId);
    if (context.mounted) context.go('/orders');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final server = conflict.server;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              _Notice(text: _explain(context, conflict)),
              const SizedBox(height: 16),
              _Comparison(mine: mine, server: server),
            ],
          ),
        ),
        ActionBar(
          children: [
            if (conflict.canKeepMine)
              FilledButton(
                onPressed: () => _keepMine(context, ref),
                child: Text(context.l10n.keepMine),
              ),
            if (server != null)
              OutlinedButton(
                onPressed: () => _useServer(context, ref),
                child: Text(context.l10n.useServerVersion),
              )
            else
              OutlinedButton(
                onPressed: () => _discard(context, ref),
                child: Text(context.l10n.discardMyOrder),
              ),
          ],
        ),
      ],
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.errorContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            Icon(Icons.warning_amber_rounded, color: colors.error),
            Expanded(
              child: Text(
                text,
                style: TextStyle(color: colors.onErrorContainer),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _explain(BuildContext context, OrderConflict conflict) {
  final server = conflict.server;
  if (server == null) return context.l10n.conflictDeleted;
  if (conflict.canKeepMine) return context.l10n.conflictChanged;
  return context.l10n.conflictLocked(server.status.name);
}

Future<bool?> _confirm(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
}) => showDialog<bool>(
  context: context,
  builder: (context) => AlertDialog(
    title: Text(title),
    content: Text(message),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: Text(context.l10n.cancel),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, true),
        child: Text(action),
      ),
    ],
  ),
);

/// Two columns, one field per row, so what differs lines up.
class _Comparison extends StatelessWidget {
  const _Comparison({required this.mine, required this.server});

  final OrderSnapshot mine;
  final OrderSnapshot? server;

  @override
  Widget build(BuildContext context) {
    final other = server;
    final l10n = context.l10n;
    final fields = <(String, List<String> Function(OrderSnapshot))>[
      (l10n.customer, (order) => [order.customerName]),
      (l10n.fieldStatus, (order) => [order.status.label(l10n)]),
      (l10n.notes, (order) => [order.notes ?? '—']),
      (l10n.items, (order) => _itemLines(context, order)),
      (l10n.total, (order) => [context.money(order.total)]),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 14,
      children: [
        Row(
          spacing: 10,
          children: [
            Expanded(
              child: _ColumnTitle(l10n.yourVersion, background: _Tone.primary),
            ),
            if (other != null)
              Expanded(
                child: _ColumnTitle(l10n.serverVersion, background: _Tone.ink),
              ),
          ],
        ),
        for (final (label, read) in fields)
          _Field(
            label: label,
            mine: read(mine),
            server: other == null ? null : read(other),
          ),
      ],
    );
  }
}

enum _Tone { primary, ink }

class _ColumnTitle extends StatelessWidget {
  const _ColumnTitle(this.text, {required this.background});

  final String text;
  final _Tone background;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: switch (background) {
          _Tone.primary => colors.primary,
          _Tone.ink => colors.secondary,
        },
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Text(
          text,
          style: TextStyle(
            color: colors.onPrimary,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

List<String> _itemLines(BuildContext context, OrderSnapshot order) => [
  for (final item in order.items)
    '${item.name}\n${item.quantity} × ${context.money(item.unitPrice)}',
];

class _Field extends StatelessWidget {
  const _Field({required this.label, required this.mine, required this.server});

  final String label;
  final List<String> mine;
  final List<String>? server;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final other = server;
    final differs = other != null && mine.join('\n') != other.join('\n');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        differs
            ? Text(
                context.l10n.fieldDiffers(label),
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.error,
                  fontWeight: FontWeight.w700,
                ),
              )
            : Text(
                label,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 10,
          children: [
            Expanded(
              child: _Cell(lines: mine, highlighted: differs),
            ),
            if (other != null) Expanded(child: _Cell(lines: other)),
          ],
        ),
      ],
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({required this.lines, this.highlighted = false});

  final List<String> lines;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: highlighted ? colors.primaryContainer : colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: highlighted ? colors.primary : colors.outlineVariant,
          width: highlighted ? 1.5 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: SizedBox(
          width: double.infinity,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 6,
            children: [for (final line in lines) Text(line)],
          ),
        ),
      ),
    );
  }
}
