/// The error body has no machine-readable code, so the type comes from the
/// status and the route called.
sealed class ApiException implements Exception {
  const ApiException(this.message);

  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

final class NetworkException extends ApiException {
  const NetworkException(super.message);
}

final class InvalidApiKeyException extends ApiException {
  const InvalidApiKeyException(super.message);
}

final class SessionExpiredException extends ApiException {
  const SessionExpiredException(super.message);
}

final class WrongCredentialsException extends ApiException {
  const WrongCredentialsException(super.message);
}

final class ForbiddenException extends ApiException {
  const ForbiddenException(super.message);
}

final class NotFoundException extends ApiException {
  const NotFoundException(super.message);
}

final class ConflictException extends ApiException {
  const ConflictException(super.message);
}

final class ValidationException extends ApiException {
  const ValidationException(super.message, this.fieldErrors);

  final Map<String, List<String>> fieldErrors;
}

final class RateLimitedException extends ApiException {
  const RateLimitedException(super.message, {this.retryAfter});

  final Duration? retryAfter;
}

final class ServerException extends ApiException {
  const ServerException(super.message, {required this.statusCode});

  final int statusCode;
}

final class UnexpectedResponseException extends ApiException {
  const UnexpectedResponseException(super.message, {required this.statusCode});

  final int statusCode;
}
