import 'dart:async';

import 'package:agentctl/src/chain/domain/entities/ledger_row.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/core/infra_failure.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:fpdart/fpdart.dart';

// quality-ignore: parameter-count — retryInfra keeps its injected sleep, clock, transient test and hooks by name, because callers and fakes across the repo pass them that way.

const List<String> transientPatterns = <String>[
  'Could not resolve host',
  'Connection reset',
  'Connection refused',
  'timed out',
  r'\bTLS\b',
  r'\bEOF\b',
  r'HTTP 5\d\d',
  r'\b50[234]\b',
  'rate limit',
  'abuse detection',
  'Failed host lookup',
  'Network is unreachable',
  'remote end hung up',
  'RPC failed',
];

final RegExp _transient = RegExp(
  transientPatterns.join('|'),
  caseSensitive: false,
);

bool transientText(String output) => _transient.hasMatch(output);

bool transientError(Object error) =>
    error is GateError && error is! InfraFailure && error.transient;

Duration infraDelay(int failures) => Duration(
  seconds: switch (failures) {
    1 => 5,
    2 => 15,
    3 => 45,
    _ => 120,
  },
);

Future<T> retryInfra<T>(
  String what,
  Future<T> Function() run, {
  required bool Function(Object error) transient,
  required Future<void> Function(Duration) sleep,
  required DateTime Function() now,
  Duration budget = const Duration(minutes: 30),
  int? maxAttempts,
  void Function(String line)? log,
  void Function(int attempts, Duration waited)? onRetried,
}) async {
  final DateTime started = now();
  Duration slept = Duration.zero;
  Duration elapsed() {
    final Duration clock = now().difference(started);
    return clock > slept ? clock : slept;
  }

  for (int attempt = 1; ; attempt++) {
    try {
      final T result = await run();
      if (attempt > 1) {
        onRetried?.call(attempt, elapsed());
      }
      return result;
    } on Object catch (e, s) {
      _rethrowUnlessTransient(e, s, transient);
      final Duration wait = _retryWait(
        what,
        e,
        attempt,
        budget - elapsed(),
        maxAttempts,
      );
      log?.call(
        '  ↻ $what failed (attempt $attempt); retrying in ${wait.inSeconds}s',
      );
      await sleep(wait);
      slept += wait;
    }
  }
}

void _rethrowUnlessTransient(
  Object error,
  StackTrace stack,
  bool Function(Object error) transient,
) {
  if (!transient(error)) {
    Error.throwWithStackTrace(error, stack);
  }
}

Duration _retryWait(
  String what,
  Object error,
  int attempt,
  Duration remaining,
  int? maxAttempts,
) {
  if (remaining <= Duration.zero ||
      (maxAttempts != null && attempt >= maxAttempts)) {
    throw InfraFailure(what, error);
  }
  final Duration wait = infraDelay(attempt);
  return wait > remaining ? remaining : wait;
}

const Symbol _displayKey = #agentctlDisplayWrite;

class InfraRetry {
  InfraRetry({
    required this.clock,
    this.budget = const Duration(minutes: 30),
    this.log,
    this.record,
  });

  final Clock clock;
  final Duration budget;
  final void Function(String line)? log;

  final void Function(LedgerRow row)? record;

  static const int displayAttempts = 2;

  static Future<T> display<T>(Future<T> Function() body) =>
      runZoned(body, zoneValues: <Object?, Object?>{_displayKey: true});

  static bool get inDisplay => Zone.current[_displayKey] == true;

  Future<T> run<T>(
    String what,
    Future<T> Function() op, {
    bool Function(Object error)? transient,
  }) => retryInfra(
    what,
    op,
    transient: transient ?? transientError,
    sleep: clock.sleep,
    now: clock.now,
    budget: budget,
    maxAttempts: inDisplay ? displayAttempts : null,
    log: log,
    onRetried: (int attempts, Duration waited) => record?.call(
      LedgerRow.retry(
        what: what,
        attempts: attempts,
        seconds: waited.inSeconds,
      ),
    ),
  );

  Future<Either<Failure, T>> runEither<T>(
    String what,
    Future<Either<Failure, T>> Function() op,
  ) async {
    try {
      return await run<Either<Failure, T>>(what, () async {
        final Either<Failure, T> result = await op();
        return result.fold(
          (Failure f) => f.transient ? throw _TransientLeft(f) : result,
          (_) => result,
        );
      }, transient: (Object e) => e is _TransientLeft);
    } on InfraFailure catch (e) {
      final Object last = e.lastError;
      return left(
        Failure.infra(
          what,
          last is _TransientLeft ? last.failure.message : '$last',
        ),
      );
    }
  }
}

class _TransientLeft implements Exception {
  _TransientLeft(this.failure);

  final Failure failure;
}
