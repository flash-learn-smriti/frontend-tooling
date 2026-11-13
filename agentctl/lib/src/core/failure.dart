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
    ProcessFailure(:final command, :final exitCode, :final stderr) =>
      "'$command' exited $exitCode: $stderr",
    FileSystemFailure(:final path, :final reason) => '$path: $reason',
    ParseFailure(:final source, :final reason) => '$source: $reason',
    TimeoutFailure(:final command, :final after) =>
      "'$command' timed out after ${after.inSeconds}s",
    GateFailure(:final text) => text,
    RetriesExhausted(:final what, :final lastError) =>
      '$what: still failing after retries: $lastError',
  };

  bool get transient => switch (this) {
    TimeoutFailure() => true,
    GateFailure(:final isTransient) => isTransient,
    ProcessFailure() ||
    FileSystemFailure() ||
    ParseFailure() ||
    RetriesExhausted() => false,
  };
}
