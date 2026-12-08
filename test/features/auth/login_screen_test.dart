import 'dart:async';

import 'package:field_orders/core/network/api_exception.dart';
import 'package:field_orders/core/router/app_router.dart';
import 'package:field_orders/features/auth/domain/auth_state.dart';
import 'package:field_orders/features/auth/domain/pending_changes_exception.dart';
import 'package:field_orders/features/auth/presentation/auth_notifier.dart';
import 'package:field_orders/features/auth/presentation/login_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/localized_app.dart';

class _FakeAuth extends Auth {
  final logins = <(String, String)>[];
  Future<void> Function()? onLogin;

  @override
  Future<AuthState> build() async => const SignedOut();

  @override
  Future<void> login(String email, String password) async {
    logins.add((email, password));
    await onLogin?.call();
  }
}

void main() {
  late _FakeAuth auth;

  setUp(() => auth = _FakeAuth());

  Future<void> openLogin(WidgetTester tester) async {
    final router = GoRouter(
      initialLocation: loginPath,
      routes: [
        GoRoute(path: loginPath, builder: (_, _) => const LoginScreen()),
        GoRoute(
          path: apiKeyPath,
          builder: (_, _) => const Scaffold(body: Text('api key screen')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [authProvider.overrideWith(() => auth)],
        child: localizedApp(router: router),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> signIn(
    WidgetTester tester, {
    String email = 'seller@example.com',
    String password = 'secret',
  }) async {
    await tester.enterText(find.widgetWithText(TextFormField, 'Email'), email);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      password,
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pump();
    await tester.pump();
  }

  testWidgets('asks for both fields and does not sign in while empty', (
    tester,
  ) async {
    await openLogin(tester);

    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();

    expect(find.text('Enter your email'), findsOneWidget);
    expect(find.text('Enter your password'), findsOneWidget);
    expect(auth.logins, isEmpty);
  });

  testWidgets('clears each field error as soon as the field is fixed', (
    tester,
  ) async {
    await openLogin(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Enter your email'), findsOneWidget);
    expect(find.text('Enter your password'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email'),
      'seller@example.com',
    );
    await tester.pump();

    expect(find.text('Enter your email'), findsNothing);
    expect(find.text('Enter your password'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      'secret',
    );
    await tester.pump();

    expect(find.text('Enter your password'), findsNothing);
    expect(auth.logins, isEmpty);
  });

  testWidgets('flags a field emptied after the user typed in it', (
    tester,
  ) async {
    await openLogin(tester);
    final email = find.widgetWithText(TextFormField, 'Email');

    expect(find.text('Enter your email'), findsNothing);

    await tester.enterText(email, 'a');
    await tester.enterText(email, '');
    await tester.pump();

    expect(find.text('Enter your email'), findsOneWidget);
  });

  testWidgets('treats a blank email as missing', (tester) async {
    await openLogin(tester);

    await signIn(tester, email: '   ');

    expect(find.text('Enter your email'), findsOneWidget);
    expect(auth.logins, isEmpty);
  });

  testWidgets('signs in with the trimmed email and the password as typed', (
    tester,
  ) async {
    await openLogin(tester);

    await signIn(tester, email: '  seller@example.com ', password: ' pass ');

    expect(auth.logins, [('seller@example.com', ' pass ')]);
    expect(find.text('Enter your email'), findsNothing);
  });

  testWidgets('submits from the keyboard on the password field', (
    tester,
  ) async {
    await openLogin(tester);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email'),
      'seller@example.com',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      'secret',
    );

    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();

    expect(auth.logins, [('seller@example.com', 'secret')]);
  });

  testWidgets('disables the form actions and shows progress while waiting', (
    tester,
  ) async {
    final pending = Completer<void>();
    auth.onLogin = () => pending.future;
    await openLogin(tester);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email'),
      'seller@example.com',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      'secret',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Sign in'), findsNothing);
    final button = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(button.onPressed, isNull);
    final keyButton = tester.widget<TextButton>(find.byType(TextButton));
    expect(keyButton.onPressed, isNull);

    pending.complete();
    await tester.pump();
  });

  group('when the sign in fails', () {
    Future<void> failWith(WidgetTester tester, Object error) async {
      auth.onLogin = () async => throw error;
      await openLogin(tester);
      await signIn(tester);
    }

    testWidgets('says the credentials are wrong', (tester) async {
      await failWith(tester, const WrongCredentialsException('nope'));

      expect(find.text('Wrong email or password.'), findsOneWidget);
    });

    testWidgets('says that signing in needs the internet', (tester) async {
      await failWith(tester, const NetworkException('offline'));

      expect(
        find.text('No connection. Signing in needs the internet.'),
        findsOneWidget,
      );
    });

    testWidgets('tells how long to wait when the server says so', (
      tester,
    ) async {
      await failWith(
        tester,
        const RateLimitedException(
          'slow down',
          retryAfter: Duration(seconds: 30),
        ),
      );

      expect(find.text('Too many attempts. Try again in 30s.'), findsOneWidget);
    });

    testWidgets('asks to try again in a moment without a wait time', (
      tester,
    ) async {
      await failWith(tester, const RateLimitedException('slow down'));

      expect(
        find.text('Too many attempts. Try again in a moment.'),
        findsOneWidget,
      );
    });

    testWidgets('lists the fields the server rejected', (tester) async {
      await failWith(
        tester,
        const ValidationException('invalid', {
          'email': ['The email is invalid.'],
          'password': ['The password is too short.'],
        }),
      );

      expect(
        find.text('The email is invalid.\nThe password is too short.'),
        findsOneWidget,
      );
    });

    testWidgets('shows the server message for anything else', (tester) async {
      await failWith(
        tester,
        const ServerException('Server exploded', statusCode: 500),
      );

      expect(find.text('Server exploded'), findsOneWidget);
    });

    testWidgets('explains unsent changes from another user', (tester) async {
      await failWith(tester, const PendingChangesException('ana@example.com'));

      expect(
        find.textContaining('ana@example.com still has changes'),
        findsOneWidget,
      );
    });

    testWidgets('lets the user try again and clears the old message', (
      tester,
    ) async {
      await failWith(tester, const WrongCredentialsException('nope'));
      expect(find.text('Wrong email or password.'), findsOneWidget);
      final retry = tester.widget<FilledButton>(find.byType(FilledButton));
      expect(retry.onPressed, isNotNull);

      auth.onLogin = null;
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.pump();
      await tester.pump();

      expect(find.text('Wrong email or password.'), findsNothing);
      expect(auth.logins, hasLength(2));
    });
  });

  testWidgets('goes to the API key screen from the link below the form', (
    tester,
  ) async {
    await openLogin(tester);

    await tester.tap(find.text('Change API key'));
    await tester.pumpAndSettle();

    expect(find.text('api key screen'), findsOneWidget);
  });
}
