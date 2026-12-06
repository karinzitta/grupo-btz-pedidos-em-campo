import 'dart:async';

import 'package:field_orders/core/network/api_exception.dart';
import 'package:field_orders/features/orders/data/orders_repository.dart';
import 'package:field_orders/features/orders/data/sync_engine_provider.dart';
import 'package:field_orders/features/orders/domain/order_conflict.dart';
import 'package:field_orders/features/orders/domain/order_snapshot.dart';
import 'package:field_orders/features/orders/presentation/order_status_label.dart';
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
      appBar: AppBar(title: const Text('Resolve conflict')),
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
              NetworkException() =>
                'Connect to the internet to compare with the server.',
              ApiException(:final message) => message,
              _ => '$error',
            }, textAlign: TextAlign.center),
            FilledButton(onPressed: onRetry, child: const Text('Try again')),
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
    await ref.read(ordersRepositoryProvider).keepMine(localId);
    unawaited(ref.read(syncEngineProvider).sync());
    if (context.mounted) context.pop();
  }

  Future<void> _useServer(BuildContext context, WidgetRef ref) async {
    final confirmed = await _confirm(
      context,
      title: 'Use the server version?',
      message: 'Your changes to this order will be lost.',
      action: 'Use server version',
    );
    if (confirmed != true || !context.mounted) return;
    await ref.read(ordersRepositoryProvider).useServer(localId);
    if (context.mounted) context.pop();
  }

  Future<void> _discard(BuildContext context, WidgetRef ref) async {
    final confirmed = await _confirm(
      context,
      title: 'Discard this order?',
      message: 'It no longer exists on the server. Your copy will be removed.',
      action: 'Discard',
    );
    if (confirmed != true || !context.mounted) return;
    await ref.read(ordersRepositoryProvider).discard(localId);
    if (context.mounted) context.go('/orders');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final server = conflict.server;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(_explain(conflict), style: theme.textTheme.bodyLarge),
              const SizedBox(height: 16),
              _Comparison(mine: mine, server: server),
            ],
          ),
        ),
        // Pinned, so the choice is within reach however long the order is.
        Material(
          elevation: 3,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 8,
                children: [
                  if (conflict.canKeepMine)
                    FilledButton(
                      onPressed: () => _keepMine(context, ref),
                      child: const Text('Keep mine'),
                    ),
                  if (server != null)
                    OutlinedButton(
                      onPressed: () => _useServer(context, ref),
                      child: const Text('Use the server version'),
                    )
                  else
                    OutlinedButton(
                      onPressed: () => _discard(context, ref),
                      child: const Text('Discard my order'),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

String _explain(OrderConflict conflict) {
  final server = conflict.server;
  if (server == null) return 'This order was deleted on the server.';
  if (conflict.canKeepMine) {
    return 'This order changed on the server after you last synced it. '
        'Choose which version to keep.';
  }
  return 'The server does not accept your change any more: the order is '
      '${server.status.label.toLowerCase()} there. You can only take the '
      "server's version.";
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
        child: const Text('Cancel'),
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
    final theme = Theme.of(context);
    final other = server;
    final fields = <(String, List<String> Function(OrderSnapshot))>[
      ('Customer', (order) => [order.customerName]),
      ('Status', (order) => [order.status.label]),
      ('Notes', (order) => [order.notes ?? '—']),
      ('Items', _itemLines),
      ('Total', (order) => ['R\$ ${order.total.toDecimalString()}']),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        Row(
          spacing: 12,
          children: [
            Expanded(
              child: Text('Your version', style: theme.textTheme.titleSmall),
            ),
            if (other != null)
              Expanded(
                child: Text(
                  'Server version',
                  style: theme.textTheme.titleSmall,
                ),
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

List<String> _itemLines(OrderSnapshot order) => [
  for (final item in order.items)
    '${item.name}\n${item.quantity} × R\$ ${item.unitPrice.toDecimalString()}',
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
      spacing: 4,
      children: [
        Text(
          differs ? '$label · differs' : label,
          style: theme.textTheme.labelLarge,
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            Expanded(
              child: _Cell(lines: mine, highlighted: differs),
            ),
            if (other != null)
              Expanded(
                child: _Cell(lines: other, highlighted: differs),
              ),
          ],
        ),
      ],
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({required this.lines, required this.highlighted});

  final List<String> lines;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: highlighted ? colors.tertiaryContainer : null,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.all(8),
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
