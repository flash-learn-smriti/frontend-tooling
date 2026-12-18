import 'package:agentctl/src/chain/domain/entities/ledger_row.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:fpdart/fpdart.dart';
import 'package:test/test.dart';

import '../../support/function_clock.dart';

void main() {
  late List<Duration> slept;
  late DateTime clock;
  late List<Map<String, Object?>> records;
  late InfraRetry retry;
  late int calls;

  const Failure transient = Failure.gate(
    'Could not resolve host',
    isTransient: true,
  );

  setUp(() {
    clock = DateTime.utc(2026, 10, 4);
    slept = <Duration>[];
    records = <Map<String, Object?>>[];
    calls = 0;
    retry = InfraRetry(
      clock: FunctionClock(() => clock, (Duration d) async {
        slept.add(d);
        clock = clock.add(d);
      }),
      record: (LedgerRow row) => records.add(row.toJson()),
    );
  });

  test('runEither returns a Right at once without sleeping', () async {
    final Either<Failure, int> r = await retry.runEither('t', () async {
      calls++;
      return right<Failure, int>(7);
    });
    expect(r, right<Failure, int>(7));
    expect(calls, 1);
    expect(slept, isEmpty);
  });

  test('runEither retries a transient Left after 5s then 15s and returns '
      'the Right that follows (A2)', () async {
    final Either<Failure, int> r = await retry.runEither('t', () async {
      calls++;
      return calls < 3 ? left<Failure, int>(transient) : right<Failure, int>(1);
    });
    expect(r, right<Failure, int>(1));
    expect(calls, 3);
    expect(slept, <Duration>[
      const Duration(seconds: 5),
      const Duration(seconds: 15),
    ]);
  });

  test('runEither returns a non-transient Left after one call', () async {
    const Failure plain = Failure.gate('rejected');
    final Either<Failure, int> r = await retry.runEither('t', () async {
      calls++;
      return left<Failure, int>(plain);
    });
    expect(r, left<Failure, int>(plain));
    expect(calls, 1);
    expect(slept, isEmpty);
  });

  test('runEither returns Failure.infra naming what and the last message '
      'once the budget is spent (A2)', () async {
    final Either<Failure, int> r = await retry.runEither(
      'gh pr list',
      () async {
        calls++;
        return left<Failure, int>(transient);
      },
    );
    expect(
      r,
      left<Failure, int>(
        const Failure.infra('gh pr list', 'Could not resolve host'),
      ),
    );
  });

  test('runEither records one retry row with attempts and seconds', () async {
    await retry.runEither('t', () async {
      calls++;
      return calls < 3 ? left<Failure, int>(transient) : right<Failure, int>(1);
    });
    expect(records, <Map<String, Object>>[
      <String, Object>{
        'kind': 'retry',
        'what': 't',
        'attempts': 3,
        'seconds': 20,
      },
    ]);
  });

  test('runEither under InfraRetry.display stops after two attempts', () async {
    final Either<Failure, int> r = await InfraRetry.display(
      () => retry.runEither('t', () async {
        calls++;
        return left<Failure, int>(transient);
      }),
    );
    expect(calls, InfraRetry.displayAttempts);
    expect(
      r,
      left<Failure, int>(const Failure.infra('t', 'Could not resolve host')),
    );
  });
}
