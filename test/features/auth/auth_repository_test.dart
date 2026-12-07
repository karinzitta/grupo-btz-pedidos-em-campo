import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:field_orders/core/database/app_database.dart';
import 'package:field_orders/core/database/enums.dart';
import 'package:field_orders/core/money.dart';
import 'package:field_orders/core/network/api_client.dart';
import 'package:field_orders/core/network/api_exception.dart';
import 'package:field_orders/core/network/api_response.dart';
import 'package:field_orders/core/storage/credential_store.dart';
import 'package:field_orders/features/auth/data/auth_repository.dart';
import 'package:field_orders/features/auth/domain/app_user.dart';
import 'package:field_orders/features/auth/domain/pending_changes_exception.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockApiClient extends Mock implements ApiClient {}

const _userJson = {
  'uuid': 'user-1',
  'name': 'Bia Seller',
  'email': 'seller@example.com',
  'type': 'seller',
};

void main() {
  late _MockApiClient api;
  late CredentialStore store;
  late AppDatabase db;
  late AuthRepository repository;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    api = _MockApiClient();
    store = CredentialStore();
    db = AppDatabase(NativeDatabase.memory());
    repository = AuthRepository(api: api, store: store, db: db);
  });
  tearDown(() => db.close());

  group('login', () {
    test('keeps the token and the user and returns the user', () async {
      when(() => api.post('/auth/login', body: any(named: 'body'))).thenAnswer(
        (_) async => const ApiResponse(
          statusCode: 200,
          data: {'access_token': 'user-token', 'user': _userJson},
        ),
      );

      final user = await repository.login('seller@example.com', 'secret');

      expect(user.email, 'seller@example.com');
      expect(user.role, UserRole.seller);
      expect(await store.readToken(), 'user-token');
      expect((await store.readUser())?.uuid, 'user-1');
      verify(
        () => api.post(
          '/auth/login',
          body: {'email': 'seller@example.com', 'password': 'secret'},
        ),
      ).called(1);
    });

    test('rejects an answer without a token and stores nothing', () async {
      when(() => api.post(any(), body: any(named: 'body'))).thenAnswer(
        (_) async =>
            const ApiResponse(statusCode: 200, data: {'user': _userJson}),
      );

      await expectLater(
        repository.login('seller@example.com', 'secret'),
        throwsA(isA<UnexpectedResponseException>()),
      );
      expect(await store.readToken(), isNull);
      expect(await store.readUser(), isNull);
    });

    test('lets wrong credentials through and stores nothing', () async {
      when(() => api.post(any(), body: any(named: 'body')))
          .thenThrow(const WrongCredentialsException('wrong'));

      await expectLater(
        repository.login('seller@example.com', 'nope'),
        throwsA(isA<WrongCredentialsException>()),
      );
      expect(await store.readToken(), isNull);
    });
  });

  group('login after someone else was signed in', () {
    const otherJson = {
      'uuid': 'user-2',
      'name': 'Caio Seller',
      'email': 'other@example.com',
      'type': 'seller',
    };

    Future<void> saveOrder(String localId, SyncStatus syncStatus) {
      final now = DateTime(2026, 12, 3);
      return db
          .into(db.orders)
          .insert(
            OrdersCompanion.insert(
              localId: localId,
              serverUuid: Value(
                syncStatus == SyncStatus.pending ? null : localId,
              ),
              customerUuid: 'customer-1',
              customerName: 'Mercado Bom Preço Ltda',
              status: OrderStatus.draft,
              total: Money.parse('10.00'),
              syncStatus: syncStatus,
              createdAt: now,
              updatedAt: now,
            ),
          );
    }

    setUp(() async {
      await store.writeSession(
        token: 'old-token',
        user: AppUser.fromJson(_userJson),
      );
      await store.clearSession();
      when(() => api.post('/auth/login', body: any(named: 'body'))).thenAnswer(
        (_) async => const ApiResponse(
          statusCode: 200,
          data: {'access_token': 'other-token', 'user': otherJson},
        ),
      );
    });

    test('is refused while the previous user has orders to send', () async {
      await saveOrder('order-1', SyncStatus.pending);

      await expectLater(
        repository.login('other@example.com', 'secret'),
        throwsA(
          isA<PendingChangesException>().having(
            (e) => e.email,
            'email',
            'seller@example.com',
          ),
        ),
      );
      expect(await store.readToken(), isNull);
      expect(await db.select(db.orders).get(), hasLength(1));
    });

    test(
      'is refused while an order of the previous user is in conflict',
      () async {
        await saveOrder('order-1', SyncStatus.conflict);

        await expectLater(
          repository.login('other@example.com', 'secret'),
          throwsA(isA<PendingChangesException>()),
        );
      },
    );

    test('drops the previous user orders when nothing is waiting', () async {
      await saveOrder('order-1', SyncStatus.synced);

      final user = await repository.login('other@example.com', 'secret');

      expect(user.uuid, 'user-2');
      expect(await store.readToken(), 'other-token');
      expect(await db.select(db.orders).get(), isEmpty);
    });

    test('lets the same user back in and keeps what is pending', () async {
      await saveOrder('order-1', SyncStatus.pending);
      when(() => api.post('/auth/login', body: any(named: 'body'))).thenAnswer(
        (_) async => const ApiResponse(
          statusCode: 200,
          data: {'access_token': 'new-token', 'user': _userJson},
        ),
      );

      await repository.login('seller@example.com', 'secret');

      expect(await store.readToken(), 'new-token');
      expect(await db.select(db.orders).get(), hasLength(1));
    });
  });

  test('confirming the user refreshes the stored copy', () async {
    await store.writeSession(
      token: 'user-token',
      user: AppUser.fromJson({..._userJson, 'name': 'Old Name'}),
    );
    when(() => api.get('/auth/me')).thenAnswer(
      (_) async => const ApiResponse(statusCode: 200, data: _userJson),
    );

    final user = await repository.fetchCurrentUser();

    expect(user.name, 'Bia Seller');
    expect((await store.readUser())?.name, 'Bia Seller');
    expect(await store.readToken(), 'user-token');
  });

  group('logout', () {
    setUp(() async {
      await store.writeApiKey('the-key');
      await store.writeSession(
        token: 'user-token',
        user: AppUser.fromJson(_userJson),
      );
    });

    test(
      'tells the server, then drops the session and keeps the key',
      () async {
        when(() => api.post('/auth/logout')).thenAnswer(
          (_) async => const ApiResponse(statusCode: 200, data: null),
        );

        await repository.logout();

        verify(() => api.post('/auth/logout')).called(1);
        expect(await store.readToken(), isNull);
        expect(await store.readUser(), isNull);
        expect(await store.readApiKey(), 'the-key');
      },
    );

    test('still signs out when the server cannot be reached', () async {
      when(() => api.post('/auth/logout'))
          .thenThrow(const NetworkException('offline'));

      await repository.logout();

      expect(await store.readToken(), isNull);
      expect(await store.readApiKey(), 'the-key');
    });
  });
}
