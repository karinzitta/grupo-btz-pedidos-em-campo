import 'package:field_orders/features/auth/domain/app_user.dart';

sealed class AuthState {
  const AuthState();
}

/// The key is missing or was rejected ([rejected]); signing in again cannot fix it.
final class NeedsApiKey extends AuthState {
  const NeedsApiKey({this.rejected = false});

  final bool rejected;
}

final class SignedOut extends AuthState {
  const SignedOut();
}

final class SignedIn extends AuthState {
  const SignedIn(this.user);

  final AppUser user;
}
