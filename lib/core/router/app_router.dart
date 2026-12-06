import 'package:field_orders/features/auth/domain/auth_state.dart';
import 'package:field_orders/features/auth/presentation/api_key_screen.dart';
import 'package:field_orders/features/auth/presentation/auth_notifier.dart';
import 'package:field_orders/features/auth/presentation/login_screen.dart';
import 'package:field_orders/features/orders/presentation/conflict_screen.dart';
import 'package:field_orders/features/orders/presentation/order_detail_screen.dart';
import 'package:field_orders/features/orders/presentation/order_form_screen.dart';
import 'package:field_orders/features/orders/presentation/orders_screen.dart';
import 'package:field_orders/l10n/l10n.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'app_router.g.dart';

const splashPath = '/';
const apiKeyPath = '/api-key';
const loginPath = '/login';
const ordersPath = '/orders';
const newOrderPath = '/orders/new';

String orderPath(String localId) => '$ordersPath/$localId';
String editOrderPath(String localId) => '${orderPath(localId)}/edit';
String conflictPath(String localId) => '${orderPath(localId)}/conflict';

/// Where the user belongs comes from the auth state alone. Signing out leaves
/// the database and the sync queue untouched.
@Riverpod(keepAlive: true)
GoRouter router(Ref ref) {
  final authChanged = ValueNotifier<int>(0);
  ref.listen(authProvider, (_, _) => authChanged.value++);
  ref.onDispose(authChanged.dispose);

  return GoRouter(
    refreshListenable: authChanged,
    initialLocation: splashPath,
    redirect: (context, state) {
      final auth = ref.read(authProvider).value;
      final at = state.matchedLocation;
      return switch (auth) {
        null => at == splashPath ? null : splashPath,
        NeedsApiKey() => at == apiKeyPath ? null : apiKeyPath,
        SignedOut() => at == loginPath || at == apiKeyPath ? null : loginPath,
        SignedIn() => at.startsWith(ordersPath) ? null : ordersPath,
      };
    },
    routes: [
      GoRoute(path: splashPath, builder: (_, _) => const _SplashScreen()),
      GoRoute(path: apiKeyPath, builder: (_, _) => const ApiKeyScreen()),
      GoRoute(path: loginPath, builder: (_, _) => const LoginScreen()),
      GoRoute(
        path: ordersPath,
        builder: (_, _) => const OrdersScreen(),
        routes: [
          // Before ':id', which would otherwise match "new".
          GoRoute(path: 'new', builder: (_, _) => const OrderFormScreen()),
          GoRoute(
            path: ':id',
            builder: (_, state) =>
                OrderDetailScreen(localId: state.pathParameters['id']!),
            routes: [
              GoRoute(
                path: 'edit',
                builder: (_, state) =>
                    OrderFormScreen(localId: state.pathParameters['id']),
              ),
              GoRoute(
                path: 'conflict',
                builder: (_, state) =>
                    ConflictScreen(localId: state.pathParameters['id']!),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}

class _SplashScreen extends ConsumerWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    return Scaffold(
      body: Center(
        child: auth.hasError
            ? Text(context.l10n.splashCredentialsError)
            : const CircularProgressIndicator(),
      ),
    );
  }
}
