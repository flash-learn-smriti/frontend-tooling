import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/core/infra_failure.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:fpdart/fpdart.dart';

extension FailureOrThrow<T> on Either<Failure, T> {
  T orThrow() => match(
    (failure) => switch (failure) {
      GateFailure(:final text, :final isTransient) => throw GateError(
        text,
        transient: isTransient,
      ),
      RetriesExhausted(:final what, :final lastError) => throw InfraFailure(
        what,
        lastError,
      ),
      _ => throw GateError(failure.message, transient: failure.transient),
    },
    (value) => value,
  );
}

extension FutureFailureOrThrow<T> on Future<Either<Failure, T>> {
  Future<T> orThrow() async => (await this).orThrow();
}

/// A thrown GateError or InfraFailure as the Failure it came from; rethrows
/// anything else.
Failure fromThrown(Object error) => switch (error) {
  InfraFailure(:final what, :final lastError) => Failure.infra(
    what,
    '$lastError',
  ),
  GateError(:final message, :final transient) => Failure.gate(
    message,
    isTransient: transient,
  ),
  _ => throw error,
};
