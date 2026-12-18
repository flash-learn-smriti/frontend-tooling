import 'package:agentctl/src/chain/domain/entities/usage.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'ledger_row.freezed.dart';
part 'ledger_row_from_json.dart';
part 'ledger_row_json.dart';

@Freezed(fromJson: false, toJson: false)
sealed class LedgerRow with _$LedgerRow {
  const factory LedgerRow.runStart({DateTime? ts}) = RunStartRow;

  const factory LedgerRow.runEnd({DateTime? ts, int? exit}) = RunEndRow;
  const factory LedgerRow.interrupted({required String key, DateTime? ts}) =
      InterruptedRow;
  const factory LedgerRow.launch({
    required String key,
    required String role,
    required int rung,
    required int attempt,
    required String model,
    required String effort,
    required String session,
    required String launch,
    DateTime? ts,
  }) = LaunchRow;
  const factory LedgerRow.watchdog({
    required String key,
    required String role,
    required String limit,
    required String session,
    DateTime? ts,
  }) = WatchdogRow;
  const factory LedgerRow.gateWatchdog({
    required String key,
    required String gate,
    required int seconds,
    DateTime? ts,
  }) = GateWatchdogRow;
  const factory LedgerRow.sleep({
    required String key,
    required int seconds,
    DateTime? ts,
  }) = SleepRow;
  const factory LedgerRow.override({
    required String key,
    required String reason,
    DateTime? ts,
  }) = OverrideRow;
  const factory LedgerRow.pass({
    required String key,
    required int rung,
    DateTime? ts,
    String? lastFailure,
  }) = PassRow;
  const factory LedgerRow.noProgress({
    required String key,
    required int rung,
    required String fingerprint,
    required String action,
    DateTime? ts,
  }) = NoProgressRow;
  const factory LedgerRow.agent({
    required String launch,
    required String key,
    required String role,
    required int rung,
    required int attempt,
    required String model,
    required String effort,
    required String session,
    required String subtype,
    DateTime? ts,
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
    required String gate,
    required bool ok,
    required int exit,
    required String summary,
    required int seconds,
    DateTime? ts,
    @Default('') String key,
    int? packagesRun,
    int? packagesCached,
  }) = GateRow;
  const factory LedgerRow.mutation({
    required String key,
    required int hunksTried,
    required int survivors,
    required int seconds,
    DateTime? ts,
    @Default(0) int skipped,
    @Default(<String>[]) List<String> notes,
  }) = MutationRow;
  const factory LedgerRow.halt({
    required String where,
    required String reason,
    required String step,
    DateTime? ts,
    @Default(false) bool infra,
  }) = HaltRow;
  const factory LedgerRow.ruling({
    required String step,
    required String verdict,
    DateTime? ts,
  }) = RulingRow;
  const factory LedgerRow.verdict({
    required String stage,
    required String id,
    required bool refuted,
    required String source,
    DateTime? ts,
    @Default('') String category,
    @Default('') String title,
    @Default('') String file,
    @Default('') String rule,
  }) = VerdictRow;
  const factory LedgerRow.deferred({
    required String stage,
    required String id,
    required String reason,
    DateTime? ts,
    @Default('') String rule,
    @Default('') String file,
  }) = DeferredRow;
  const factory LedgerRow.lessonDropped({
    required String reason,
    required Map<String, Object?> entry,
    DateTime? ts,
  }) = LessonDroppedRow;
  const factory LedgerRow.retry({
    required String what,
    required int attempts,
    required int seconds,
    DateTime? ts,
  }) = RetryRow;
  const factory LedgerRow.reverted({
    required List<String> paths,
    DateTime? ts,
  }) = RevertedRow;
  const factory LedgerRow.redacted({
    required String where,
    required List<String> names,
    DateTime? ts,
  }) = RedactedRow;
  const factory LedgerRow.amendment({
    required String step,
    required String sha,
    required String summary,
    DateTime? ts,
  }) = AmendmentRow;
  const factory LedgerRow.warning({
    required String where,
    required String message,
    DateTime? ts,
  }) = WarningRow;
  const factory LedgerRow.unknown({
    required Map<String, Object?> raw,
    DateTime? ts,
  }) = UnknownRow;
  const LedgerRow._();

  factory LedgerRow.fromJson(Map<String, Object?> json) => _rowFromJson(json);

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
    MutationRow() => 'mutation',
    HaltRow() => 'halt',
    RulingRow() => 'ruling',
    VerdictRow() => 'verdict',
    DeferredRow() => 'deferred',
    LessonDroppedRow() => 'lesson_dropped',
    RetryRow() => 'retry',
    RevertedRow() => 'reverted',
    RedactedRow() => 'redacted',
    AmendmentRow() => 'amendment',
    WarningRow() => 'warning',
    UnknownRow(:final Map<String, Object?> raw) =>
      raw['kind'] == null ? '' : '${raw['kind']}',
  };
}
