import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/core/infra_failure.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:fpdart/fpdart.dart';

extension FailureOrThrow<T> on Either<Failure, T> {
  T orThrow() => match(
    (Failure failure) => switch (failure) {
      GateFailure(:final String text, :final bool isTransient) =>
        throw GateError(text, transient: isTransient),
      RetriesExhausted(:final String what, :final String lastError) =>
        throw InfraFailure(what, lastError),
      _ => throw GateError(failure.message, transient: failure.transient),
    },
    (T value) => value,
  );
}

extension FutureFailureOrThrow<T> on Future<Either<Failure, T>> {
  Future<T> orThrow() async => (await this).orThrow();
}

Failure fromThrown(Object error) => switch (error) {
  InfraFailure(:final String what, :final Object lastError) => Failure.infra(
    what,
    '$lastError',
  ),
  GateError(:final String message, :final bool transient) => Failure.gate(
    message,
    isTransient: transient,
  ),
  // ignore: only_throw_errors
  _ => throw error,
};
