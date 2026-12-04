import 'package:field_orders/features/auth/domain/app_user.dart';

sealed class AuthState {
  const AuthState();
}

/// No API key yet: first launch without a key in `env.json`.
final class NeedsApiKey extends AuthState {
  const NeedsApiKey();
}

final class SignedOut extends AuthState {
  const SignedOut();
}

final class SignedIn extends AuthState {
  const SignedIn(this.user);

  final AppUser user;
}
