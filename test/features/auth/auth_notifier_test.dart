import 'package:drift/native.dart';
import 'package:field_orders/core/database/app_database.dart';
import 'package:field_orders/core/database/database_provider.dart';
import 'package:field_orders/core/database/enums.dart';
import 'package:field_orders/core/money.dart';
import 'package:field_orders/core/network/api_exception.dart';
import 'package:field_orders/core/storage/credential_store.dart';
import 'package:field_orders/features/auth/data/auth_repository.dart';
import 'package:field_orders/features/auth/domain/app_user.dart';
import 'package:field_orders/features/auth/domain/auth_state.dart';
import 'package:field_orders/features/auth/presentation/auth_notifier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

const _seller = AppUser(
  uuid: 'user-1',
  name: 'Bia Seller',
  email: 'seller@example.com',
  role: UserRole.seller,
);

void main() {
  late AppDatabase db;
  late _MockAuthRepository repository;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repository = _MockAuthRepository();
    when(repository.fetchCurrentUser).thenAnswer((_) async => _seller);
  });
  tearDown(() => db.close());

  Future<ProviderContainer> signedInContainer() async {
    FlutterSecureStorage.setMockInitialValues({});
    final store = CredentialStore();
    await store.writeApiKey('the-key');
    await store.writeSession(token: 'user-token', user: _seller);

    final container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(repository),
        appDatabaseProvider.overrideWithValue(db),
      ],
    );
    addTearDown(container.dispose);
    expect(await container.read(authProvider.future), isA<SignedIn>());
    return container;
  }

  group('session expired', () {
    test('signs out and drops only the token and the user', () async {
      final container = await signedInContainer();

      await container
          .read(authProvider.notifier)
          .handleAuthFailure(const SessionExpiredException('expired'));

      expect(container.read(authProvider).value, isA<SignedOut>());
      final store = container.read(credentialStoreProvider);
      expect(await store.readToken(), isNull);
      expect(await store.readUser(), isNull);
      expect(await store.readApiKey(), 'the-key');
    });

    test('keeps the local orders and the sync queue', () async {
      final container = await signedInContainer();
      final now = DateTime.utc(2026, 12, 4, 10);
      await db
          .into(db.orders)
          .insert(
            OrdersCompanion.insert(
              localId: 'order-1',
              customerUuid: 'customer-1',
              customerName: 'Mercado Bom Preço Ltda',
              status: OrderStatus.draft,
              total: Money.parse('18.90'),
              syncStatus: SyncStatus.pending,
              createdAt: now,
              updatedAt: now,
            ),
          );
      await db
          .into(db.syncQueue)
          .insert(
            SyncQueueCompanion.insert(
              orderLocalId: 'order-1',
              operation: SyncOperation.create,
              payload: '{}',
            ),
          );

      await container
          .read(authProvider.notifier)
          .handleAuthFailure(const SessionExpiredException('expired'));

      expect(await db.select(db.orders).get(), hasLength(1));
      expect(await db.select(db.syncQueue).get(), hasLength(1));
    });

    test('is ignored when nobody is signed in', () async {
      FlutterSecureStorage.setMockInitialValues({'api_key': 'the-key'});
      final container = ProviderContainer(
        overrides: [authRepositoryProvider.overrideWithValue(repository)],
      );
      addTearDown(container.dispose);
      expect(await container.read(authProvider.future), isA<SignedOut>());

      await container
          .read(authProvider.notifier)
          .handleAuthFailure(const SessionExpiredException('expired'));

      expect(container.read(authProvider).value, isA<SignedOut>());
    });
  });

  group('rejected key', () {
    test('asks for a new key and keeps the stored session', () async {
      final container = await signedInContainer();

      await container
          .read(authProvider.notifier)
          .handleAuthFailure(const InvalidApiKeyException('bad key'));

      final state = container.read(authProvider).value;
      expect(state, isA<NeedsApiKey>());
      expect((state! as NeedsApiKey).rejected, isTrue);
    });

    test('saving a new key goes back to a fresh login', () async {
      final container = await signedInContainer();
      final auth = container.read(authProvider.notifier);
      await auth.handleAuthFailure(const InvalidApiKeyException('bad key'));

      await auth.saveApiKey('  new-key ');

      expect(container.read(authProvider).value, isA<SignedOut>());
      final store = container.read(credentialStoreProvider);
      expect(await store.readApiKey(), 'new-key');
      expect(await store.readToken(), isNull);
    });
  });

  test('an offline confirmation keeps the stored user signed in', () async {
    when(repository.fetchCurrentUser).thenThrow(const NetworkException('off'));

    final container = await signedInContainer();
    await Future<void>.delayed(Duration.zero);

    expect(container.read(authProvider).value, isA<SignedIn>());
  });

  group('signing in and out', () {
    Future<ProviderContainer> signedOutContainer() async {
      FlutterSecureStorage.setMockInitialValues({'api_key': 'the-key'});
      final container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(repository),
          appDatabaseProvider.overrideWithValue(db),
        ],
      );
      addTearDown(container.dispose);
      expect(await container.read(authProvider.future), isA<SignedOut>());
      return container;
    }

    test('a login signs the user in', () async {
      final container = await signedOutContainer();
      when(() => repository.login('seller@example.com', 'secret'))
          .thenAnswer((_) async => _seller);

      await container
          .read(authProvider.notifier)
          .login('seller@example.com', 'secret');

      final state = container.read(authProvider).value;
      expect((state! as SignedIn).user.email, 'seller@example.com');
    });

    test('wrong credentials leave the user signed out', () async {
      final container = await signedOutContainer();
      when(() => repository.login(any(), any()))
          .thenThrow(const WrongCredentialsException('wrong'));

      await expectLater(
        container.read(authProvider.notifier).login('seller@example.com', 'x'),
        throwsA(isA<WrongCredentialsException>()),
      );

      expect(container.read(authProvider).value, isA<SignedOut>());
    });

    test('signing out keeps the local orders and the sync queue', () async {
      final container = await signedInContainer();
      when(repository.logout).thenAnswer((_) async {});
      final now = DateTime.utc(2026, 12, 4, 10);
      await db
          .into(db.orders)
          .insert(
            OrdersCompanion.insert(
              localId: 'order-1',
              customerUuid: 'customer-1',
              customerName: 'Mercado Bom Preço Ltda',
              status: OrderStatus.draft,
              total: Money.parse('18.90'),
              syncStatus: SyncStatus.pending,
              createdAt: now,
              updatedAt: now,
            ),
          );
      await db
          .into(db.syncQueue)
          .insert(
            SyncQueueCompanion.insert(
              orderLocalId: 'order-1',
              operation: SyncOperation.create,
              payload: '{}',
            ),
          );

      await container.read(authProvider.notifier).logout();

      expect(container.read(authProvider).value, isA<SignedOut>());
      expect(await db.select(db.orders).get(), hasLength(1));
      expect(await db.select(db.syncQueue).get(), hasLength(1));
    });
  });

  test('asks for a key when none is stored or built in', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final container = ProviderContainer(
      overrides: [authRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);

    expect(await container.read(authProvider.future), isA<NeedsApiKey>());
  });
}
