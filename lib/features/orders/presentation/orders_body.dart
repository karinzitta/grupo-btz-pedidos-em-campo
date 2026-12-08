import 'package:field_orders/core/database/enums.dart';
import 'package:field_orders/core/network/api_exception.dart';
import 'package:field_orders/features/orders/presentation/api_error_message.dart';
import 'package:field_orders/features/orders/presentation/orders_list_notifier.dart';
import 'package:field_orders/features/orders/presentation/orders_list_view.dart';
import 'package:field_orders/features/orders/presentation/orders_skeleton.dart';
import 'package:field_orders/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

class OrdersBody extends StatelessWidget {
  const OrdersBody({
    required this.list,
    required this.filter,
    required this.search,
    required this.onRetry,
    required this.onRetryMore,
    super.key,
  });

  final OrdersListState list;
  final OrderStatus? filter;
  final String search;
  final Future<void> Function() onRetry;
  final Future<void> Function() onRetryMore;

  @override
  Widget build(BuildContext context) {
    if (list.isLoading) return const OrdersSkeleton();
    if (list.hasFailed) {
      return _FailedMessage(error: list.error!, onRetry: onRetry);
    }
    if (list.isEmpty) return _EmptyMessage(filter: filter, search: search);
    return OrdersListView(list: list, onRetryMore: onRetryMore);
  }
}

class _FailedMessage extends StatelessWidget {
  const _FailedMessage({required this.error, required this.onRetry});

  final ApiException error;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return _Message(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 16,
        children: [
          const _MessageIcon(Icons.cloud_off),
          Text(describeApiError(context, error), textAlign: TextAlign.center),
          FilledButton(
            onPressed: onRetry,
            style: FilledButton.styleFrom(minimumSize: const Size(160, 54)),
            child: Text(context.l10n.tryAgain),
          ),
        ],
      ),
    );
  }
}

class _EmptyMessage extends StatelessWidget {
  const _EmptyMessage({required this.filter, required this.search});

  final OrderStatus? filter;
  final String search;

  @override
  Widget build(BuildContext context) {
    return _Message(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 16,
        children: [
          const _MessageIcon(Icons.inbox_outlined),
          Text(
            textAlign: TextAlign.center,
            search.isNotEmpty
                ? context.l10n.noOrdersMatch(search)
                : filter == null
                ? context.l10n.noOrdersYet
                : context.l10n.noOrdersWithStatus(filter!.name),
          ),
        ],
      ),
    );
  }
}

/// Scrollable so pull-to-refresh also works on the error and empty states.
class _Message extends StatelessWidget {
  const _Message({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: SizedBox(
          height: constraints.maxHeight,
          child: Center(child: child),
        ),
      ),
    );
  }
}

class _MessageIcon extends StatelessWidget {
  const _MessageIcon(this.icon);

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return CircleAvatar(
      radius: 32,
      backgroundColor: colors.secondaryContainer,
      foregroundColor: colors.onSurfaceVariant,
      child: Icon(icon, size: 30),
    );
  }
}
