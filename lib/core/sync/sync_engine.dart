import 'dart:async';

/// Decides when the queue is drained. What a single request does lives in the
/// orders repository; this only owns the triggers, the one-at-a-time rule and
/// the wake-up for the next retry.
class SyncEngine {
  SyncEngine({
    required this._drain,
    required this._nextRetryAt,
    required this._clearBackoff,
    required this._canSync,
    this._now = DateTime.now,
  });

  final Future<void> Function() _drain;
  final Future<DateTime?> Function() _nextRetryAt;
  final Future<void> Function() _clearBackoff;
  final bool Function() _canSync;
  final DateTime Function() _now;

  Future<void>? _running;
  var _again = false;
  Timer? _timer;
  var _disposed = false;

  /// Drains the queue. A call during a run does not start a second one: it
  /// makes the running one go around again, so a write that lands mid-run is
  /// not left waiting for the next trigger.
  Future<void> sync() {
    final running = _running;
    if (running != null) {
      _again = true;
      return running;
    }
    if (!_canSync() || _disposed) return Future.value();
    return _running = _run().whenComplete(() => _running = null);
  }

  /// A wait that came from being offline means nothing once the network is
  /// back, so it is dropped before syncing.
  Future<void> networkRestored() async {
    await _clearBackoff();
    await sync();
  }

  Future<void> _run() async {
    _timer?.cancel();
    do {
      _again = false;
      await _drain();
    } while (_again && _canSync() && !_disposed);
    await _scheduleRetry();
  }

  Future<void> _scheduleRetry() async {
    final at = await _nextRetryAt();
    if (at == null || _disposed) return;
    final wait = at.difference(_now());
    _timer = Timer(wait.isNegative ? Duration.zero : wait, () {
      unawaited(sync());
    });
  }

  void dispose() {
    _disposed = true;
    _timer?.cancel();
  }
}
