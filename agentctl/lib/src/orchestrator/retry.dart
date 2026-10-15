import 'dart:async';

import 'package:fpdart/fpdart.dart';

import '../chain/domain/entities/ledger_row.dart';
import '../core/failure.dart';
import '../result.dart';
import '../workspace/data/system_clock.dart';
import '../workspace/domain/clock.dart';

/// A network-shaped failure outlived its retry budget. A [GateError], so a
/// command with no halt report to write still ends on its message; a
/// [ChainRun] turns it into an infrastructure halt.
class InfraFailure extends GateError {
  InfraFailure(this.what, this.lastError)
    : super('$what: still failing after retries: $lastError');

  final String what;
  final Object lastError;
}

/// What `gh`, `git` and `flutter pub get` print when the network or GitHub
/// is down rather than the request wrong. One list, matched case-blind.
const transientPatterns = [
  r'Could not resolve host',
  r'Connection reset',
  r'Connection refused',
  r'timed out',
  r'\bTLS\b',
  r'\bEOF\b',
  r'HTTP 5\d\d',
  r'\b50[234]\b',
  r'rate limit',
  r'abuse detection',
  r'Failed host lookup',
  r'Network is unreachable',
  r'remote end hung up',
  r'RPC failed',
];

final _transient = RegExp(transientPatterns.join('|'), caseSensitive: false);

bool transientText(String output) => _transient.hasMatch(output);

/// A failure of `gh`, `git` or pub that retrying may cure: a [GateError] its
/// raiser marked [GateError.transient]. An [InfraFailure] already spent a
/// budget.
bool transientError(Object error) =>
    error is GateError && error is! InfraFailure && error.transient;

/// Seconds to wait after the [failures]th failure: 5, 15, 45, then 120.
Duration infraDelay(int failures) => Duration(
  seconds: switch (failures) {
    1 => 5,
    2 => 15,
    3 => 45,
    _ => 120,
  },
);

/// Runs [run], again after each [transient] failure, until [budget] is spent;
/// then [InfraFailure]. Any other error is rethrown at once. [maxAttempts]
/// caps the tries too. [onRetried] hears of a call that needed more than one.
///
/// The budget counts the later of the clock and the sleeps taken, so an
/// injected [sleep] that does not move [now] still ends.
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
  final started = now();
  var slept = Duration.zero;
  Duration elapsed() {
    final clock = now().difference(started);
    return clock > slept ? clock : slept;
  }

  for (var attempt = 1; ; attempt++) {
    try {
      final result = await run();
      if (attempt > 1) onRetried?.call(attempt, elapsed());
      return result;
    } on Object catch (e) {
      if (!transient(e)) rethrow;
      final remaining = budget - elapsed();
      if (remaining <= Duration.zero ||
          (maxAttempts != null && attempt >= maxAttempts)) {
        throw InfraFailure(what, e);
      }
      var wait = infraDelay(attempt);
      if (wait > remaining) wait = remaining;
      log?.call(
        '  ↻ $what failed (attempt $attempt); retrying in ${wait.inSeconds}s',
      );
      await sleep(wait);
      slept += wait;
    }
  }
}

const _displayKey = #agentctlDisplayWrite;

/// [retryInfra] with a run's clock, budget, log and ledger.
class InfraRetry {
  InfraRetry({
    this.clock = const SystemClock(),
    this.budget = const Duration(minutes: 30),
    this.log,
    this.record,
  });

  final Clock clock;
  final Duration budget;
  final void Function(String line)? log;

  /// Gets `{kind: retry, what, attempts, seconds}` for a call that needed
  /// a retry.
  final void Function(LedgerRow row)? record;

  /// Tries a display write gets (W63): it never holds a run up.
  static const displayAttempts = 2;

  /// Runs [body], and every [run] under it, with the display budget:
  /// [displayAttempts] tries, not [budget]. How a caller says a GitHub write
  /// is only for show, without the write knowing.
  static Future<T> display<T>(Future<T> Function() body) =>
      runZoned(body, zoneValues: {_displayKey: true});

  /// Whether the caller runs under [display].
  static bool get inDisplay => Zone.current[_displayKey] == true;

  /// [op] again after a transient failure ([transientError] unless given).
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
    onRetried: (attempts, waited) => record?.call(
      LedgerRow.retry(
        what: what,
        attempts: attempts,
        seconds: waited.inSeconds,
      ),
    ),
  );

  /// [op] again after a transient Left, with [run]'s delays, budget, display
  /// cap, log and record.
  Future<Either<Failure, T>> runEither<T>(
    String what,
    Future<Either<Failure, T>> Function() op,
  ) async {
    try {
      return await run<Either<Failure, T>>(what, () async {
        final result = await op();
        return result.fold(
          (f) => f.transient ? throw _TransientLeft(f) : result,
          (_) => result,
        );
      }, transient: (e) => e is _TransientLeft);
    } on InfraFailure catch (e) {
      final last = e.lastError;
      return left(
        Failure.infra(
          what,
          last is _TransientLeft ? last.failure.message : '$last',
        ),
      );
    }
  }
}

/// A transient [Failure] in flight through [retryInfra].
class _TransientLeft implements Exception {
  _TransientLeft(this.failure);

  final Failure failure;
}
