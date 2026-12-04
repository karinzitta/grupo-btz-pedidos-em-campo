import 'package:field_orders/features/auth/domain/auth_state.dart';
import 'package:field_orders/features/auth/presentation/api_key_screen.dart';
import 'package:field_orders/features/auth/presentation/auth_notifier.dart';
import 'package:field_orders/features/auth/presentation/login_screen.dart';
import 'package:field_orders/features/orders/presentation/orders_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'app_router.g.dart';

const splashPath = '/';
const apiKeyPath = '/api-key';
const loginPath = '/login';
const ordersPath = '/orders';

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
        SignedIn() => at == ordersPath ? null : ordersPath,
      };
    },
    routes: [
      GoRoute(path: splashPath, builder: (_, _) => const _SplashScreen()),
      GoRoute(path: apiKeyPath, builder: (_, _) => const ApiKeyScreen()),
      GoRoute(path: loginPath, builder: (_, _) => const LoginScreen()),
      GoRoute(path: ordersPath, builder: (_, _) => const OrdersScreen()),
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
            ? const Text('Could not read the stored credentials.')
            : const CircularProgressIndicator(),
      ),
    );
  }
}
