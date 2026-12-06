import 'dart:math';

/// Exponential wait before attempt number [attempts] + 1: 2 s, 4 s, 8 s, up to
/// five minutes. The cap keeps a long outage from pushing the next try out of
/// reach.
Duration retryDelay(int attempts) {
  const cap = 300;
  return Duration(seconds: min(1 << min(attempts, 9), cap));
}
