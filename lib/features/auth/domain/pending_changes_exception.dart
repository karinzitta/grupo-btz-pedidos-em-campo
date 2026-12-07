/// Thrown when someone else tries to sign in while [email] still has orders
/// waiting to be sent from this device.
final class PendingChangesException implements Exception {
  const PendingChangesException(this.email);

  final String email;

  @override
  String toString() => 'PendingChangesException: unsent changes from $email';
}
