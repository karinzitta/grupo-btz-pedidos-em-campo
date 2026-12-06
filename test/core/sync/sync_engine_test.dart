import 'dart:async';

import 'package:field_orders/core/sync/retry_delay.dart';
import 'package:field_orders/core/sync/sync_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late List<String> calls;
  late bool signedIn;
  late DateTime? retryAt;
  late DateTime now;
  late Future<void> Function() drain;

  SyncEngine build() => SyncEngine(
    drain: () {
      calls.add('drain');
      return drain();
    },
    nextRetryAt: () async => retryAt,
    clearBackoff: () async => calls.add('clear'),
    canSync: () => signedIn,
    now: () => now,
  );

  setUp(() {
    calls = [];
    signedIn = true;
    retryAt = null;
    now = DateTime.utc(2026, 12, 4, 12);
    drain = () async {};
  });

  test('drains the queue once per call', () async {
    final engine = build();

    await engine.sync();
    await engine.sync();

    expect(calls, ['drain', 'drain']);
  });

  test('does nothing while signed out', () async {
    signedIn = false;
    final engine = build();

    await engine.sync();

    expect(calls, isEmpty);
  });

  test(
    'a call during a run does not start a second one but is not lost',
    () async {
      final first = Completer<void>();
      var runs = 0;
      drain = () {
        runs++;
        return runs == 1 ? first.future : Future.value();
      };
      final engine = build();

      final running = engine.sync();
      await pumpEventQueue();
      final during = engine.sync();
      await pumpEventQueue();
      expect(runs, 1);

      first.complete();
      await Future.wait([running, during]);

      expect(runs, 2);
    },
  );

  test('several calls during a run add only one more pass', () async {
    final first = Completer<void>();
    var runs = 0;
    drain = () {
      runs++;
      return runs == 1 ? first.future : Future.value();
    };
    final engine = build();

    final running = engine.sync();
    await pumpEventQueue();
    unawaited(engine.sync());
    unawaited(engine.sync());
    unawaited(engine.sync());
    first.complete();
    await running;

    expect(runs, 2);
  });

  test('coming back online drops the waits before syncing', () async {
    final engine = build();

    await engine.networkRestored();

    expect(calls, ['clear', 'drain']);
  });

  testWidgets('wakes up when the earliest wait is over', (tester) async {
    retryAt = now.add(const Duration(seconds: 30));
    final engine = build();

    await engine.sync();
    expect(calls, ['drain']);

    // By the time the timer fires, the wait has passed.
    retryAt = null;
    now = now.add(const Duration(seconds: 30));
    await tester.pump(const Duration(seconds: 29));
    expect(calls, ['drain']);
    await tester.pump(const Duration(seconds: 2));

    expect(calls, ['drain', 'drain']);
    engine.dispose();
  });

  testWidgets('a retry timer is dropped when the engine is disposed', (
    tester,
  ) async {
    retryAt = now.add(const Duration(seconds: 30));
    final engine = build();
    await engine.sync();

    engine.dispose();
    await tester.pump(const Duration(minutes: 1));

    expect(calls, ['drain']);
  });

  group('retryDelay', () {
    test('doubles each attempt', () {
      expect(
        [for (var i = 1; i <= 4; i++) retryDelay(i).inSeconds],
        [2, 4, 8, 16],
      );
    });

    test('stops growing at five minutes', () {
      expect(retryDelay(9), const Duration(minutes: 5));
      expect(retryDelay(500), const Duration(minutes: 5));
    });
  });
}
