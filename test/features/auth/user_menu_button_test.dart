import 'package:field_orders/features/auth/domain/app_user.dart';
import 'package:field_orders/features/auth/domain/auth_state.dart';
import 'package:field_orders/features/auth/presentation/auth_notifier.dart';
import 'package:field_orders/features/auth/presentation/user_menu_button.dart';
import 'package:field_orders/core/l10n/locale_controller.dart';
import 'package:field_orders/l10n/l10n.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _LocalizedHome extends ConsumerWidget {
  const _LocalizedHome();

  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp(
    locale: ref.watch(localeControllerProvider) ?? const Locale('en'),
    localizationsDelegates: localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: const Scaffold(body: UserMenuButton()),
  );
}

class _SignedInAs extends Auth {
  _SignedInAs(this.user);

  final AppUser user;
  var signedOut = false;

  @override
  Future<AuthState> build() async => SignedIn(user);

  @override
  Future<void> logout() async => signedOut = true;
}

AppUser _user({required String name}) => AppUser(
  uuid: 'user-1',
  name: name,
  email: 'seller@example.com',
  role: UserRole.seller,
);

void main() {
  late _SignedInAs auth;
  late SharedPreferences preferences;

  Future<void> openMenu(WidgetTester tester, AppUser user) async {
    auth = _SignedInAs(user);
    SharedPreferences.setMockInitialValues({});
    preferences = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authProvider.overrideWith(() => auth),
          sharedPreferencesProvider.overrideWithValue(preferences),
        ],
        child: const _LocalizedHome(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Account'));
    await tester.pumpAndSettle();
  }

  testWidgets('shows the name of the signed in user', (tester) async {
    await openMenu(tester, _user(name: 'Ana Souza'));

    expect(find.text('Ana Souza'), findsOneWidget);
    expect(find.text('AS'), findsOneWidget);
    expect(find.text('seller@example.com'), findsNothing);
  });

  testWidgets('falls back to the email when the name is blank', (tester) async {
    await openMenu(tester, _user(name: '  '));

    expect(find.text('seller@example.com'), findsOneWidget);
    expect(find.text('S'), findsOneWidget);
  });

  testWidgets('signs the user out from the menu', (tester) async {
    await openMenu(tester, _user(name: 'Ana Souza'));

    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();

    expect(auth.signedOut, isTrue);
  });

  testWidgets('switches the language and remembers it', (tester) async {
    await openMenu(tester, _user(name: 'Ana Souza'));
    expect(find.text('Language'), findsOneWidget);

    await tester.tap(find.text('PT'));
    await tester.pumpAndSettle();

    expect(find.text('Idioma'), findsOneWidget);
    expect(find.text('Sair'), findsOneWidget);
    expect(preferences.getString('locale'), 'pt');
  });
}
