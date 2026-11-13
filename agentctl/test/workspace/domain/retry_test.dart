import 'package:agentctl/src/chain/domain/entities/ledger_row.dart';
import 'package:agentctl/src/core/infra_failure.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:test/test.dart';

import '../../support/function_clock.dart';

/// A clock only [sleep] moves, so a test never waits.
class _Clock {
  var time = DateTime.utc(2026, 10, 4);
  final slept = <Duration>[];

  DateTime now() => time;

  Future<void> sleep(Duration d) async {
    slept.add(d);
    time = time.add(d);
  }

  Duration get total => slept.fold(Duration.zero, (a, b) => a + b);
}

Future<T> _retry<T>(
  _Clock clock,
  Future<T> Function() run, {
  bool Function(Object)? transient,
  Duration budget = const Duration(minutes: 30),
  int? maxAttempts,
  List<String>? log,
  void Function(int, Duration)? onRetried,
}) => retryInfra(
  'gh pr list',
  run,
  transient: transient ?? (e) => e is GateError,
  sleep: clock.sleep,
  now: clock.now,
  budget: budget,
  maxAttempts: maxAttempts,
  log: log?.add,
  onRetried: onRetried,
);

void main() {
  group('retryInfra', () {
    test('succeeds on the third try, after 5 s and 15 s', () async {
      final clock = _Clock();
      var calls = 0;
      final got = await _retry(clock, () async {
        if (++calls < 3) throw GateError('Connection reset');
        return 'ok';
      });
      expect(got, 'ok');
      expect(calls, 3);
      expect(clock.slept, [
        const Duration(seconds: 5),
        const Duration(seconds: 15),
      ]);
    });

    test('backs off 5 s, 15 s, 45 s, then 2 min each', () async {
      final clock = _Clock();
      var calls = 0;
      await _retry(clock, () async {
        if (++calls < 7) throw GateError('timed out');
      });
      expect(clock.slept.map((d) => d.inSeconds), [5, 15, 45, 120, 120, 120]);
    });

    test('gives up after the budget with an InfraFailure', () async {
      final clock = _Clock();
      var calls = 0;
      await expectLater(
        _retry(clock, () async {
          calls++;
          throw GateError('Could not resolve host');
        }),
        throwsA(
          isA<InfraFailure>()
              .having((e) => e.what, 'what', 'gh pr list')
              .having((e) => e.lastError, 'lastError', isA<GateError>())
              .having((e) => e.message, 'message', contains('resolve host')),
        ),
      );
      expect(calls, greaterThan(5));
      expect(clock.total, const Duration(minutes: 30));
    });

    test('total sleep never exceeds the budget', () async {
      for (final minutes in [1, 7, 30]) {
        final clock = _Clock();
        final budget = Duration(minutes: minutes);
        await expectLater(
          _retry(clock, () async => throw GateError('502'), budget: budget),
          throwsA(isA<InfraFailure>()),
        );
        expect(clock.total, lessThanOrEqualTo(budget), reason: '$minutes min');
      }
    });

    test('a clock that never moves still ends on the sleeps alone', () async {
      var calls = 0;
      final slept = <Duration>[];
      await expectLater(
        retryInfra<void>(
          'x',
          () async {
            calls++;
            throw GateError('timed out');
          },
          transient: (_) => true,
          sleep: (d) async => slept.add(d),
          now: () => DateTime.utc(2026),
        ),
        throwsA(isA<InfraFailure>()),
      );
      expect(calls, lessThan(40));
    });

    test('a non-transient error is rethrown at once, untouched', () async {
      final clock = _Clock();
      var calls = 0;
      final error = GateError('not logged in');
      await expectLater(
        _retry(clock, () async {
          calls++;
          throw error;
        }, transient: (_) => false),
        throwsA(same(error)),
      );
      expect(calls, 1);
      expect(clock.slept, isEmpty);
    });

    test('maxAttempts caps the tries', () async {
      final clock = _Clock();
      var calls = 0;
      await expectLater(
        _retry(clock, () async {
          calls++;
          throw GateError('timed out');
        }, maxAttempts: 2),
        throwsA(isA<InfraFailure>()),
      );
      expect(calls, 2);
      expect(clock.slept, [const Duration(seconds: 5)]);
    });

    test('logs each retry on one line: what, attempt, next delay', () async {
      final clock = _Clock();
      final log = <String>[];
      var calls = 0;
      await _retry(clock, () async {
        if (++calls < 3) throw GateError('timed out');
      }, log: log);
      expect(log, hasLength(2));
      expect(log.first, allOf(contains('gh pr list'), contains('attempt 1')));
      expect(log.first, contains('5s'));
      expect(log.every((l) => !l.contains('\n')), isTrue);
    });

    test(
      'reports what a needed retry cost, and nothing for a clean call',
      () async {
        final clock = _Clock();
        final reports = <(int, Duration)>[];
        await _retry(
          clock,
          () async => 1,
          onRetried: (a, d) => reports.add((a, d)),
        );
        expect(reports, isEmpty);
        var calls = 0;
        await _retry(clock, () async {
          if (++calls < 3) throw GateError('timed out');
        }, onRetried: (a, d) => reports.add((a, d)));
        expect(reports, [(3, const Duration(seconds: 20))]);
      },
    );
  });

  group('transientText', () {
    test('matches network-shaped failures, whatever the case', () {
      for (final text in [
        'Could not resolve host: github.com',
        'read tcp: connection reset by peer',
        'Connection refused',
        'dial tcp: i/o timeout... Timed out',
        'TLS handshake timeout',
        'unexpected EOF',
        'HTTP 500: Internal Server Error',
        'HTTP 502',
        'gh: Bad gateway (502)',
        '503 Service Unavailable',
        'HTTP 504',
        'API rate limit exceeded',
        'You have exceeded a secondary rate limit',
        'abuse detection mechanism',
        'Failed host lookup: github.com',
        'connect: Network is unreachable',
        'fatal: the remote end hung up unexpectedly',
        'error: RPC failed; HTTP 500',
      ]) {
        expect(transientText(text), isTrue, reason: text);
      }
    });

    test('leaves what needs a human alone', () {
      for (final text in [
        'You are not logged into any GitHub hosts',
        'Could not resolve to a Repository with the name x',
        'HTTP 404: Not Found',
        'HTTP 422: Validation Failed',
        '! [rejected] main -> main (non-fast-forward)',
        'Permission denied (publickey)',
        'issue #5024 not found',
        'step 4500 failed',
        '',
      ]) {
        expect(transientText(text), isFalse, reason: text);
      }
    });
  });

  group('InfraRetry', () {
    test('retries a transient GateError and records what it cost', () async {
      final clock = _Clock();
      final records = <Map<String, Object?>>[];
      final retry = InfraRetry(
        clock: FunctionClock(clock.now, clock.sleep),
        record: (row) => records.add(row.toJson()),
      );
      var calls = 0;
      final got = await retry.run('gh pr view', () async {
        if (++calls < 3) throw GateError('HTTP 502', transient: true);
        return 7;
      });
      expect(got, 7);
      expect(records, [
        {'kind': 'retry', 'what': 'gh pr view', 'attempts': 3, 'seconds': 20},
      ]);
    });

    test('does not retry a GateError that needs a human, even if it reads like one', () async {
      final clock = _Clock();
      final retry = InfraRetry(clock: FunctionClock(clock.now, clock.sleep));
      var calls = 0;
      await expectLater(
        retry.run('gh pr view', () async {
          calls++;
          throw GateError('gh issue view 502 failed: not found');
        }),
        throwsA(
          isA<GateError>().having((e) => e, 'type', isNot(isA<InfraFailure>())),
        ),
      );
      expect(calls, 1);
    });

    test('never retries an InfraFailure from inside a retry', () async {
      final clock = _Clock();
      final retry = InfraRetry(clock: FunctionClock(clock.now, clock.sleep));
      var calls = 0;
      await expectLater(
        retry.run('outer', () async {
          calls++;
          throw InfraFailure('inner', GateError('timed out', transient: true));
        }),
        throwsA(isA<InfraFailure>()),
      );
      expect(calls, 1);
    });

    test(
      'inside InfraRetry.display a failure gets two tries, not 30 min',
      () async {
        final clock = _Clock();
        final retry = InfraRetry(clock: FunctionClock(clock.now, clock.sleep));
        var calls = 0;
        await expectLater(
          InfraRetry.display(
            () => retry.run('gh pr edit', () async {
              calls++;
              throw GateError('timed out', transient: true);
            }),
          ),
          throwsA(isA<InfraFailure>()),
        );
        expect(calls, 2);
        expect(clock.total, lessThan(const Duration(minutes: 1)));
      },
    );

    test('takes its budget from the constructor', () async {
      final clock = _Clock();
      final retry = InfraRetry(
        clock: FunctionClock(clock.now, clock.sleep),
        budget: const Duration(minutes: 2),
      );
      await expectLater(
        retry.run(
          'x',
          () async => throw GateError('timed out', transient: true),
        ),
        throwsA(isA<InfraFailure>()),
      );
      expect(clock.total, const Duration(minutes: 2));
    });
  });
}
