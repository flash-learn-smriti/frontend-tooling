import 'package:freezed_annotation/freezed_annotation.dart';

part 'failure.freezed.dart';

@freezed
sealed class Failure with _$Failure {
  const Failure._();

  const factory Failure.process(String command, int exitCode, String stderr) =
      ProcessFailure;
  const factory Failure.fileSystem(String path, String reason) =
      FileSystemFailure;
  const factory Failure.parse(String source, String reason) = ParseFailure;
  const factory Failure.timeout(String command, Duration after) =
      TimeoutFailure;
  const factory Failure.gate(String text, {@Default(false) bool isTransient}) =
      GateFailure;
  const factory Failure.infra(String what, String lastError) = RetriesExhausted;

  String get message => switch (this) {
    ProcessFailure(
      :final String command,
      :final int exitCode,
      :final String stderr,
    ) =>
      "'$command' exited $exitCode: $stderr",
    FileSystemFailure(:final String path, :final String reason) =>
      '$path: $reason',
    ParseFailure(:final String source, :final String reason) =>
      '$source: $reason',
    TimeoutFailure(:final String command, :final Duration after) =>
      "'$command' timed out after ${after.inSeconds}s",
    GateFailure(:final String text) => text,
    RetriesExhausted(:final String what, :final String lastError) =>
      '$what: still failing after retries: $lastError',
  };

  bool get transient => switch (this) {
    TimeoutFailure() => true,
    GateFailure(:final bool isTransient) => isTransient,
    ProcessFailure() ||
    FileSystemFailure() ||
    ParseFailure() ||
    RetriesExhausted() => false,
  };
}
