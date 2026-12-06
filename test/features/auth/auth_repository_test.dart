import 'package:field_orders/core/network/api_client.dart';
import 'package:field_orders/core/network/api_exception.dart';
import 'package:field_orders/core/network/api_response.dart';
import 'package:field_orders/core/storage/credential_store.dart';
import 'package:field_orders/features/auth/data/auth_repository.dart';
import 'package:field_orders/features/auth/domain/app_user.dart';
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
  late AuthRepository repository;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    api = _MockApiClient();
    store = CredentialStore();
    repository = AuthRepository(api: api, store: store);
  });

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
