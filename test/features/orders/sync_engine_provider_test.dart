import 'dart:async';

import 'package:field_orders/features/auth/domain/app_user.dart';
import 'package:field_orders/features/auth/domain/auth_state.dart';
import 'package:field_orders/features/auth/presentation/auth_notifier.dart';
import 'package:field_orders/features/orders/data/orders_repository.dart';
import 'package:field_orders/features/orders/data/sync_engine_provider.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockOrdersRepository extends Mock implements OrdersRepository {}

class _TestAuth extends Auth {
  @override
  Future<AuthState> build() async => const SignedOut();

  void signIn() => state = const AsyncData(
    SignedIn(
      AppUser(
        uuid: 'user-1',
        name: 'Sam',
        email: 'sam@example.com',
        role: UserRole.seller,
      ),
    ),
  );

  void signOut() => state = const AsyncData(SignedOut());
}

void main() {
  // AppLifecycleListener, used by the engine, needs a binding.
  TestWidgetsFlutterBinding.ensureInitialized();

  late _MockOrdersRepository repository;
  late StreamController<bool> online;
  late ProviderContainer container;

  setUp(() {
    repository = _MockOrdersRepository();
    when(() => repository.syncPending()).thenAnswer((_) async {});
    when(() => repository.nextRetryAt()).thenAnswer((_) async => null);
    when(() => repository.clearBackoff()).thenAnswer((_) async {});
    online = StreamController<bool>.broadcast();
    container = ProviderContainer(
      overrides: [
        ordersRepositoryProvider.overrideWithValue(repository),
        authProvider.overrideWith(_TestAuth.new),
        onlineProvider.overrideWith((ref) => online.stream),
      ],
    );
    addTearDown(() {
      container.dispose();
      online.close();
    });
  });

  Future<_TestAuth> start() async {
    await container.read(authProvider.future);
    container.listen(syncEngineProvider, (_, _) {});
    await pumpEventQueue();
    return container.read(authProvider.notifier) as _TestAuth;
  }

  test('stays idle while signed out', () async {
    await start();
    online.add(true);
    await pumpEventQueue();

    verifyNever(() => repository.syncPending());
  });

  test('resumes the queue when the user signs in again', () async {
    final auth = await start();

    auth.signIn();
    await pumpEventQueue();

    verify(() => repository.syncPending()).called(1);
  });

  test('a signed out user keeps the queue untouched', () async {
    final auth = await start();
    auth.signIn();
    await pumpEventQueue();
    clearInteractions(repository);

    auth.signOut();
    await pumpEventQueue();
    online.add(true);
    await pumpEventQueue();

    verifyNever(() => repository.syncPending());
  });

  test('syncs when the network comes back, dropping the waits', () async {
    final auth = await start();
    auth.signIn();
    await pumpEventQueue();
    clearInteractions(repository);

    online.add(true);
    await pumpEventQueue();

    verifyInOrder([
      () => repository.clearBackoff(),
      () => repository.syncPending(),
    ]);
  });

  test('going offline does not sync', () async {
    final auth = await start();
    auth.signIn();
    await pumpEventQueue();
    clearInteractions(repository);

    online.add(false);
    await pumpEventQueue();

    verifyNever(() => repository.syncPending());
  });

  test('syncs when the app comes back to the foreground', () async {
    final auth = await start();
    auth.signIn();
    await pumpEventQueue();
    clearInteractions(repository);

    TestWidgetsFlutterBinding.instance
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await pumpEventQueue();

    verify(() => repository.syncPending()).called(1);
  });

  test('coming back to the foreground while signed out does nothing', () async {
    await start();

    TestWidgetsFlutterBinding.instance
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await pumpEventQueue();

    verifyNever(() => repository.syncPending());
  });
}
