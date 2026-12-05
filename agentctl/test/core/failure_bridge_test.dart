import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/infra_failure.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:fpdart/fpdart.dart';
import 'package:test/test.dart';

void main() {
  test('orThrow returns the value of a Right, on an Either and on a Future '
      'of one', () async {
    const Either<Failure, int> right = Right<Failure, int>(7);
    expect(right.orThrow(), 7);
    expect(await Future<Either<Failure, int>>.value(right).orThrow(), 7);
  });

  test('orThrow on a gate failure throws a GateError with its text and '
      'transient flag (A1)', () {
    const Either<Failure, int> left = Left<Failure, int>(
      Failure.gate('gh pr list --head x failed: HTTP 502', isTransient: true),
    );
    expect(
      left.orThrow,
      throwsA(
        isA<GateError>()
            .having(
              (GateError e) => e.message,
              'message',
              'gh pr list --head x failed: HTTP 502',
            )
            .having((GateError e) => e.transient, 'transient', isTrue),
      ),
    );
  });

  test('orThrow on an infra failure throws an InfraFailure with its what '
      'and last error (A2)', () {
    const Either<Failure, int> left = Left<Failure, int>(
      Failure.infra('gh pr list', 'HTTP 502'),
    );
    expect(
      left.orThrow,
      throwsA(
        isA<InfraFailure>()
            .having((InfraFailure e) => e.what, 'what', 'gh pr list')
            .having(
              (InfraFailure e) => '${e.lastError}',
              'lastError',
              'HTTP 502',
            )
            .having(
              (InfraFailure e) => e.message,
              'message',
              'gh pr list: still failing after retries: HTTP 502',
            ),
      ),
    );
  });

  test('orThrow on a process failure throws a GateError carrying the '
      "failure's message", () {
    const Failure failure = Failure.process('git push', 128, 'denied');
    const Either<Failure, int> left = Left<Failure, int>(failure);
    expect(
      left.orThrow,
      throwsA(
        isA<GateError>()
            .having((GateError e) => e.message, 'message', failure.message)
            .having(
              (GateError e) => e.transient,
              'transient',
              failure.transient,
            ),
      ),
    );
  });

  test('fromThrown maps a GateError and an InfraFailure back to the failure '
      'they came from (A1, A2)', () {
    expect(
      fromThrown(GateError('gh failed: HTTP 502', transient: true)),
      const Failure.gate('gh failed: HTTP 502', isTransient: true),
    );
    expect(
      fromThrown(InfraFailure('gh pr list', 'HTTP 502')),
      const Failure.infra('gh pr list', 'HTTP 502'),
    );
  });

  test('fromThrown rethrows an error that is neither', () {
    expect(() => fromThrown(StateError('boom')), throwsStateError);
  });
}
