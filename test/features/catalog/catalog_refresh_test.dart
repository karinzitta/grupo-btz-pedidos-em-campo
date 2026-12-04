import 'package:field_orders/features/auth/data/auth_repository.dart';
import 'package:field_orders/features/auth/domain/app_user.dart';
import 'package:field_orders/features/auth/domain/auth_state.dart';
import 'package:field_orders/features/auth/presentation/auth_notifier.dart';
import 'package:field_orders/features/catalog/data/catalog_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockCatalogRepository extends Mock implements CatalogRepository {}

class _MockAuthRepository extends Mock implements AuthRepository {}

const _seller = AppUser(
  uuid: 'user-1',
  name: 'Sam Seller',
  email: 'seller@example.com',
  role: UserRole.seller,
);

void main() {
  late _MockCatalogRepository catalog;
  late _MockAuthRepository auth;

  setUp(() {
    catalog = _MockCatalogRepository();
    auth = _MockAuthRepository();
    when(catalog.refresh).thenAnswer((_) async {});
    when(auth.fetchCurrentUser).thenAnswer((_) async => _seller);
  });

  ProviderContainer container() {
    final container = ProviderContainer(
      overrides: [
        catalogRepositoryProvider.overrideWithValue(catalog),
        authRepositoryProvider.overrideWithValue(auth),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  test('downloads the catalog once the stored session is read', () async {
    FlutterSecureStorage.setMockInitialValues({
      'api_key': 'the-key',
      'token': 'user-token',
      'user':
          '{"uuid":"user-1","name":"Sam Seller","email":"seller@example.com",'
          '"type":"seller"}',
    });
    final c = container();

    c.listen(catalogRefreshProvider, (_, _) {});
    expect(await c.read(authProvider.future), isA<SignedIn>());
    await c.read(catalogRefreshProvider.future);

    verify(catalog.refresh).called(1);
  });

  test('does not download while signed out', () async {
    FlutterSecureStorage.setMockInitialValues({'api_key': 'the-key'});
    final c = container();

    c.listen(catalogRefreshProvider, (_, _) {});
    expect(await c.read(authProvider.future), isA<SignedOut>());
    await c.read(catalogRefreshProvider.future);

    verifyNever(catalog.refresh);
  });
}
