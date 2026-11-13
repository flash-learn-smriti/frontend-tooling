import 'package:freezed_annotation/freezed_annotation.dart';

import 'usage.dart';

part 'ledger_row.freezed.dart';
part 'ledger_row_from_json.dart';
part 'ledger_row_json.dart';

/// One line of a chain's ledger; `ts` is stamped by the `Ledger`.
@Freezed(fromJson: false, toJson: false)
sealed class LedgerRow with _$LedgerRow {
  const LedgerRow._();

  /// A decoded ledger line; `ts` parsed when present; a missing or unknown
  /// `kind` is `unknown`.
  factory LedgerRow.fromJson(Map<String, Object?> json) => _rowFromJson(json);

  /// The `kind` `toJson` writes; unknown: `raw['kind']` as a string or `''`.
  String get kind => switch (this) {
    RunStartRow() => 'run_start',
    RunEndRow() => 'run_end',
    InterruptedRow() => 'interrupted',
    LaunchRow() => 'launch',
    WatchdogRow() || GateWatchdogRow() => 'watchdog',
    SleepRow() => 'sleep',
    OverrideRow() => 'override',
    PassRow() => 'pass',
    NoProgressRow() => 'no_progress',
    AgentRow() => 'agent',
    GateRow() => 'gate',
    HaltRow() => 'halt',
    RulingRow() => 'ruling',
    VerdictRow() => 'verdict',
    DeferredRow() => 'deferred',
    LessonDroppedRow() => 'lesson_dropped',
    RetryRow() => 'retry',
    RevertedRow() => 'reverted',
    RedactedRow() => 'redacted',
    UnknownRow(:final raw) => raw['kind'] == null ? '' : '${raw['kind']}',
  };

  const factory LedgerRow.runStart({DateTime? ts}) = RunStartRow;
  const factory LedgerRow.runEnd({DateTime? ts, int? exit}) = RunEndRow;
  const factory LedgerRow.interrupted({DateTime? ts, required String key}) =
      InterruptedRow;
  const factory LedgerRow.launch({
    DateTime? ts,
    required String key,
    required String role,
    required int rung,
    required int attempt,
    required String model,
    required String effort,
    required String session,
    required String launch,
  }) = LaunchRow;
  const factory LedgerRow.watchdog({
    DateTime? ts,
    required String key,
    required String role,
    required String limit,
    required String session,
  }) = WatchdogRow;
  const factory LedgerRow.gateWatchdog({
    DateTime? ts,
    required String key,
    required String gate,
    required int seconds,
  }) = GateWatchdogRow;
  const factory LedgerRow.sleep({
    DateTime? ts,
    required String key,
    required int seconds,
  }) = SleepRow;
  const factory LedgerRow.override({
    DateTime? ts,
    required String key,
    required String reason,
  }) = OverrideRow;
  const factory LedgerRow.pass({
    DateTime? ts,
    required String key,
    required int rung,
    String? lastFailure,
  }) = PassRow;
  const factory LedgerRow.noProgress({
    DateTime? ts,
    required String key,
    required int rung,
    required String fingerprint,
    required String action,
  }) = NoProgressRow;

  const factory LedgerRow.agent({
    DateTime? ts,
    required String launch,
    required String key,
    required String role,
    required int rung,
    required int attempt,
    required String model,
    required String effort,
    required String session,
    required String subtype,
    String? status,
    @Default(0) int turns,
    @Default(0) int durationMs,
    @Default(Usage()) Usage usage,
    @Default(0) double costUsd,
    @Default(0) int calls,
    @Default(0) int firstContext,
    @Default(0) int peakContext,
    @Default(<String, int>{}) Map<String, int> tools,
    @Default(<String>[]) List<String> denials,
    @Default(false) bool reconciled,
  }) = AgentRow;
  const factory LedgerRow.gate({
    DateTime? ts,
    required String gate,
    @Default('') String key,
    required bool ok,
    required int exit,
    required String summary,
    required int seconds,
    int? packagesRun,
    int? packagesCached,
  }) = GateRow;
  const factory LedgerRow.halt({
    DateTime? ts,
    required String where,
    required String reason,
    required String step,
    @Default(false) bool infra,
  }) = HaltRow;
  const factory LedgerRow.ruling({
    DateTime? ts,
    required String step,
    required String verdict,
  }) = RulingRow;
  const factory LedgerRow.verdict({
    DateTime? ts,
    required String stage,
    required String id,
    required bool refuted,
    required String source,
  }) = VerdictRow;
  const factory LedgerRow.deferred({
    DateTime? ts,
    required String stage,
    required String id,
    required String reason,
  }) = DeferredRow;
  const factory LedgerRow.lessonDropped({
    DateTime? ts,
    required String reason,
    required Map<String, Object?> entry,
  }) = LessonDroppedRow;
  const factory LedgerRow.retry({
    DateTime? ts,
    required String what,
    required int attempts,
    required int seconds,
  }) = RetryRow;
  const factory LedgerRow.reverted({
    DateTime? ts,
    required List<String> paths,
  }) = RevertedRow;
  const factory LedgerRow.redacted({
    DateTime? ts,
    required String where,
    required List<String> names,
  }) = RedactedRow;
  const factory LedgerRow.unknown({
    DateTime? ts,
    required Map<String, Object?> raw,
  }) = UnknownRow;
}
