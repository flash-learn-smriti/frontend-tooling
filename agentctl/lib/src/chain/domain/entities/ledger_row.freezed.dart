// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'ledger_row.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$LedgerRow {

 DateTime? get ts;
/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LedgerRowCopyWith<LedgerRow> get copyWith => _$LedgerRowCopyWithImpl<LedgerRow>(this as LedgerRow, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as LedgerRow;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LedgerRow&&(identical(other.ts, _this.ts) || other.ts == _this.ts));
}


@override
int get hashCode {
  final _this = this as LedgerRow;
  return Object.hash(runtimeType,_this.ts);
}

@override
String toString() {
  final _this = this as LedgerRow;
  return 'LedgerRow(ts: ${_this.ts})';
}


}

/// @nodoc
abstract mixin class $LedgerRowCopyWith<$Res>  {
  factory $LedgerRowCopyWith(LedgerRow value, $Res Function(LedgerRow) _then) = _$LedgerRowCopyWithImpl;
@useResult
$Res call({
 DateTime? ts
});




}
/// @nodoc
class _$LedgerRowCopyWithImpl<$Res>
    implements $LedgerRowCopyWith<$Res> {
  _$LedgerRowCopyWithImpl(this._self, this._then);

  final LedgerRow _self;
  final $Res Function(LedgerRow) _then;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? ts = freezed,}) {
  return _then(_self.copyWith(
ts: freezed == ts ? _self.ts : ts // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [LedgerRow].
extension LedgerRowPatterns on LedgerRow {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( RunStartRow value)?  runStart,TResult Function( RunEndRow value)?  runEnd,TResult Function( InterruptedRow value)?  interrupted,TResult Function( LaunchRow value)?  launch,TResult Function( WatchdogRow value)?  watchdog,TResult Function( GateWatchdogRow value)?  gateWatchdog,TResult Function( SleepRow value)?  sleep,TResult Function( OverrideRow value)?  override,TResult Function( PassRow value)?  pass,TResult Function( NoProgressRow value)?  noProgress,TResult Function( AgentRow value)?  agent,TResult Function( GateRow value)?  gate,TResult Function( MutationRow value)?  mutation,TResult Function( HaltRow value)?  halt,TResult Function( RulingRow value)?  ruling,TResult Function( VerdictRow value)?  verdict,TResult Function( DeferredRow value)?  deferred,TResult Function( LessonDroppedRow value)?  lessonDropped,TResult Function( RetryRow value)?  retry,TResult Function( RevertedRow value)?  reverted,TResult Function( RedactedRow value)?  redacted,TResult Function( AmendmentRow value)?  amendment,TResult Function( WarningRow value)?  warning,TResult Function( UnknownRow value)?  unknown,required TResult orElse(),}){
final _that = this;
switch (_that) {
case RunStartRow() when runStart != null:
return runStart(_that);case RunEndRow() when runEnd != null:
return runEnd(_that);case InterruptedRow() when interrupted != null:
return interrupted(_that);case LaunchRow() when launch != null:
return launch(_that);case WatchdogRow() when watchdog != null:
return watchdog(_that);case GateWatchdogRow() when gateWatchdog != null:
return gateWatchdog(_that);case SleepRow() when sleep != null:
return sleep(_that);case OverrideRow() when override != null:
return override(_that);case PassRow() when pass != null:
return pass(_that);case NoProgressRow() when noProgress != null:
return noProgress(_that);case AgentRow() when agent != null:
return agent(_that);case GateRow() when gate != null:
return gate(_that);case MutationRow() when mutation != null:
return mutation(_that);case HaltRow() when halt != null:
return halt(_that);case RulingRow() when ruling != null:
return ruling(_that);case VerdictRow() when verdict != null:
return verdict(_that);case DeferredRow() when deferred != null:
return deferred(_that);case LessonDroppedRow() when lessonDropped != null:
return lessonDropped(_that);case RetryRow() when retry != null:
return retry(_that);case RevertedRow() when reverted != null:
return reverted(_that);case RedactedRow() when redacted != null:
return redacted(_that);case AmendmentRow() when amendment != null:
return amendment(_that);case WarningRow() when warning != null:
return warning(_that);case UnknownRow() when unknown != null:
return unknown(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( RunStartRow value)  runStart,required TResult Function( RunEndRow value)  runEnd,required TResult Function( InterruptedRow value)  interrupted,required TResult Function( LaunchRow value)  launch,required TResult Function( WatchdogRow value)  watchdog,required TResult Function( GateWatchdogRow value)  gateWatchdog,required TResult Function( SleepRow value)  sleep,required TResult Function( OverrideRow value)  override,required TResult Function( PassRow value)  pass,required TResult Function( NoProgressRow value)  noProgress,required TResult Function( AgentRow value)  agent,required TResult Function( GateRow value)  gate,required TResult Function( MutationRow value)  mutation,required TResult Function( HaltRow value)  halt,required TResult Function( RulingRow value)  ruling,required TResult Function( VerdictRow value)  verdict,required TResult Function( DeferredRow value)  deferred,required TResult Function( LessonDroppedRow value)  lessonDropped,required TResult Function( RetryRow value)  retry,required TResult Function( RevertedRow value)  reverted,required TResult Function( RedactedRow value)  redacted,required TResult Function( AmendmentRow value)  amendment,required TResult Function( WarningRow value)  warning,required TResult Function( UnknownRow value)  unknown,}){
final _that = this;
switch (_that) {
case RunStartRow():
return runStart(_that);case RunEndRow():
return runEnd(_that);case InterruptedRow():
return interrupted(_that);case LaunchRow():
return launch(_that);case WatchdogRow():
return watchdog(_that);case GateWatchdogRow():
return gateWatchdog(_that);case SleepRow():
return sleep(_that);case OverrideRow():
return override(_that);case PassRow():
return pass(_that);case NoProgressRow():
return noProgress(_that);case AgentRow():
return agent(_that);case GateRow():
return gate(_that);case MutationRow():
return mutation(_that);case HaltRow():
return halt(_that);case RulingRow():
return ruling(_that);case VerdictRow():
return verdict(_that);case DeferredRow():
return deferred(_that);case LessonDroppedRow():
return lessonDropped(_that);case RetryRow():
return retry(_that);case RevertedRow():
return reverted(_that);case RedactedRow():
return redacted(_that);case AmendmentRow():
return amendment(_that);case WarningRow():
return warning(_that);case UnknownRow():
return unknown(_that);}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( RunStartRow value)?  runStart,TResult? Function( RunEndRow value)?  runEnd,TResult? Function( InterruptedRow value)?  interrupted,TResult? Function( LaunchRow value)?  launch,TResult? Function( WatchdogRow value)?  watchdog,TResult? Function( GateWatchdogRow value)?  gateWatchdog,TResult? Function( SleepRow value)?  sleep,TResult? Function( OverrideRow value)?  override,TResult? Function( PassRow value)?  pass,TResult? Function( NoProgressRow value)?  noProgress,TResult? Function( AgentRow value)?  agent,TResult? Function( GateRow value)?  gate,TResult? Function( MutationRow value)?  mutation,TResult? Function( HaltRow value)?  halt,TResult? Function( RulingRow value)?  ruling,TResult? Function( VerdictRow value)?  verdict,TResult? Function( DeferredRow value)?  deferred,TResult? Function( LessonDroppedRow value)?  lessonDropped,TResult? Function( RetryRow value)?  retry,TResult? Function( RevertedRow value)?  reverted,TResult? Function( RedactedRow value)?  redacted,TResult? Function( AmendmentRow value)?  amendment,TResult? Function( WarningRow value)?  warning,TResult? Function( UnknownRow value)?  unknown,}){
final _that = this;
switch (_that) {
case RunStartRow() when runStart != null:
return runStart(_that);case RunEndRow() when runEnd != null:
return runEnd(_that);case InterruptedRow() when interrupted != null:
return interrupted(_that);case LaunchRow() when launch != null:
return launch(_that);case WatchdogRow() when watchdog != null:
return watchdog(_that);case GateWatchdogRow() when gateWatchdog != null:
return gateWatchdog(_that);case SleepRow() when sleep != null:
return sleep(_that);case OverrideRow() when override != null:
return override(_that);case PassRow() when pass != null:
return pass(_that);case NoProgressRow() when noProgress != null:
return noProgress(_that);case AgentRow() when agent != null:
return agent(_that);case GateRow() when gate != null:
return gate(_that);case MutationRow() when mutation != null:
return mutation(_that);case HaltRow() when halt != null:
return halt(_that);case RulingRow() when ruling != null:
return ruling(_that);case VerdictRow() when verdict != null:
return verdict(_that);case DeferredRow() when deferred != null:
return deferred(_that);case LessonDroppedRow() when lessonDropped != null:
return lessonDropped(_that);case RetryRow() when retry != null:
return retry(_that);case RevertedRow() when reverted != null:
return reverted(_that);case RedactedRow() when redacted != null:
return redacted(_that);case AmendmentRow() when amendment != null:
return amendment(_that);case WarningRow() when warning != null:
return warning(_that);case UnknownRow() when unknown != null:
return unknown(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( DateTime? ts)?  runStart,TResult Function( DateTime? ts,  int? exit)?  runEnd,TResult Function( String key,  DateTime? ts)?  interrupted,TResult Function( String key,  String role,  int rung,  int attempt,  String model,  String effort,  String session,  String launch,  DateTime? ts)?  launch,TResult Function( String key,  String role,  String limit,  String session,  DateTime? ts)?  watchdog,TResult Function( String key,  String gate,  int seconds,  DateTime? ts)?  gateWatchdog,TResult Function( String key,  int seconds,  DateTime? ts)?  sleep,TResult Function( String key,  String reason,  DateTime? ts)?  override,TResult Function( String key,  int rung,  DateTime? ts,  String? lastFailure)?  pass,TResult Function( String key,  int rung,  String fingerprint,  String action,  DateTime? ts)?  noProgress,TResult Function( String launch,  String key,  String role,  int rung,  int attempt,  String model,  String effort,  String session,  String subtype,  DateTime? ts,  String? status,  int turns,  int durationMs,  Usage usage,  double costUsd,  int calls,  int firstContext,  int peakContext,  Map<String, int> tools,  List<String> denials,  bool reconciled)?  agent,TResult Function( String gate,  bool ok,  int exit,  String summary,  int seconds,  DateTime? ts,  String key,  int? packagesRun,  int? packagesCached)?  gate,TResult Function( String key,  int hunksTried,  int survivors,  int seconds,  DateTime? ts,  int skipped,  List<String> notes)?  mutation,TResult Function( String where,  String reason,  String step,  DateTime? ts,  bool infra)?  halt,TResult Function( String step,  String verdict,  DateTime? ts)?  ruling,TResult Function( String stage,  String id,  bool refuted,  String source,  DateTime? ts,  String category,  String title,  String file,  String rule)?  verdict,TResult Function( String stage,  String id,  String reason,  DateTime? ts,  String rule,  String file)?  deferred,TResult Function( String reason,  Map<String, Object?> entry,  DateTime? ts)?  lessonDropped,TResult Function( String what,  int attempts,  int seconds,  DateTime? ts)?  retry,TResult Function( List<String> paths,  DateTime? ts)?  reverted,TResult Function( String where,  List<String> names,  DateTime? ts)?  redacted,TResult Function( String step,  String sha,  String summary,  DateTime? ts)?  amendment,TResult Function( String where,  String message,  DateTime? ts)?  warning,TResult Function( Map<String, Object?> raw,  DateTime? ts)?  unknown,required TResult orElse(),}) {final _that = this;
switch (_that) {
case RunStartRow() when runStart != null:
return runStart(_that.ts);case RunEndRow() when runEnd != null:
return runEnd(_that.ts,_that.exit);case InterruptedRow() when interrupted != null:
return interrupted(_that.key,_that.ts);case LaunchRow() when launch != null:
return launch(_that.key,_that.role,_that.rung,_that.attempt,_that.model,_that.effort,_that.session,_that.launch,_that.ts);case WatchdogRow() when watchdog != null:
return watchdog(_that.key,_that.role,_that.limit,_that.session,_that.ts);case GateWatchdogRow() when gateWatchdog != null:
return gateWatchdog(_that.key,_that.gate,_that.seconds,_that.ts);case SleepRow() when sleep != null:
return sleep(_that.key,_that.seconds,_that.ts);case OverrideRow() when override != null:
return override(_that.key,_that.reason,_that.ts);case PassRow() when pass != null:
return pass(_that.key,_that.rung,_that.ts,_that.lastFailure);case NoProgressRow() when noProgress != null:
return noProgress(_that.key,_that.rung,_that.fingerprint,_that.action,_that.ts);case AgentRow() when agent != null:
return agent(_that.launch,_that.key,_that.role,_that.rung,_that.attempt,_that.model,_that.effort,_that.session,_that.subtype,_that.ts,_that.status,_that.turns,_that.durationMs,_that.usage,_that.costUsd,_that.calls,_that.firstContext,_that.peakContext,_that.tools,_that.denials,_that.reconciled);case GateRow() when gate != null:
return gate(_that.gate,_that.ok,_that.exit,_that.summary,_that.seconds,_that.ts,_that.key,_that.packagesRun,_that.packagesCached);case MutationRow() when mutation != null:
return mutation(_that.key,_that.hunksTried,_that.survivors,_that.seconds,_that.ts,_that.skipped,_that.notes);case HaltRow() when halt != null:
return halt(_that.where,_that.reason,_that.step,_that.ts,_that.infra);case RulingRow() when ruling != null:
return ruling(_that.step,_that.verdict,_that.ts);case VerdictRow() when verdict != null:
return verdict(_that.stage,_that.id,_that.refuted,_that.source,_that.ts,_that.category,_that.title,_that.file,_that.rule);case DeferredRow() when deferred != null:
return deferred(_that.stage,_that.id,_that.reason,_that.ts,_that.rule,_that.file);case LessonDroppedRow() when lessonDropped != null:
return lessonDropped(_that.reason,_that.entry,_that.ts);case RetryRow() when retry != null:
return retry(_that.what,_that.attempts,_that.seconds,_that.ts);case RevertedRow() when reverted != null:
return reverted(_that.paths,_that.ts);case RedactedRow() when redacted != null:
return redacted(_that.where,_that.names,_that.ts);case AmendmentRow() when amendment != null:
return amendment(_that.step,_that.sha,_that.summary,_that.ts);case WarningRow() when warning != null:
return warning(_that.where,_that.message,_that.ts);case UnknownRow() when unknown != null:
return unknown(_that.raw,_that.ts);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( DateTime? ts)  runStart,required TResult Function( DateTime? ts,  int? exit)  runEnd,required TResult Function( String key,  DateTime? ts)  interrupted,required TResult Function( String key,  String role,  int rung,  int attempt,  String model,  String effort,  String session,  String launch,  DateTime? ts)  launch,required TResult Function( String key,  String role,  String limit,  String session,  DateTime? ts)  watchdog,required TResult Function( String key,  String gate,  int seconds,  DateTime? ts)  gateWatchdog,required TResult Function( String key,  int seconds,  DateTime? ts)  sleep,required TResult Function( String key,  String reason,  DateTime? ts)  override,required TResult Function( String key,  int rung,  DateTime? ts,  String? lastFailure)  pass,required TResult Function( String key,  int rung,  String fingerprint,  String action,  DateTime? ts)  noProgress,required TResult Function( String launch,  String key,  String role,  int rung,  int attempt,  String model,  String effort,  String session,  String subtype,  DateTime? ts,  String? status,  int turns,  int durationMs,  Usage usage,  double costUsd,  int calls,  int firstContext,  int peakContext,  Map<String, int> tools,  List<String> denials,  bool reconciled)  agent,required TResult Function( String gate,  bool ok,  int exit,  String summary,  int seconds,  DateTime? ts,  String key,  int? packagesRun,  int? packagesCached)  gate,required TResult Function( String key,  int hunksTried,  int survivors,  int seconds,  DateTime? ts,  int skipped,  List<String> notes)  mutation,required TResult Function( String where,  String reason,  String step,  DateTime? ts,  bool infra)  halt,required TResult Function( String step,  String verdict,  DateTime? ts)  ruling,required TResult Function( String stage,  String id,  bool refuted,  String source,  DateTime? ts,  String category,  String title,  String file,  String rule)  verdict,required TResult Function( String stage,  String id,  String reason,  DateTime? ts,  String rule,  String file)  deferred,required TResult Function( String reason,  Map<String, Object?> entry,  DateTime? ts)  lessonDropped,required TResult Function( String what,  int attempts,  int seconds,  DateTime? ts)  retry,required TResult Function( List<String> paths,  DateTime? ts)  reverted,required TResult Function( String where,  List<String> names,  DateTime? ts)  redacted,required TResult Function( String step,  String sha,  String summary,  DateTime? ts)  amendment,required TResult Function( String where,  String message,  DateTime? ts)  warning,required TResult Function( Map<String, Object?> raw,  DateTime? ts)  unknown,}) {final _that = this;
switch (_that) {
case RunStartRow():
return runStart(_that.ts);case RunEndRow():
return runEnd(_that.ts,_that.exit);case InterruptedRow():
return interrupted(_that.key,_that.ts);case LaunchRow():
return launch(_that.key,_that.role,_that.rung,_that.attempt,_that.model,_that.effort,_that.session,_that.launch,_that.ts);case WatchdogRow():
return watchdog(_that.key,_that.role,_that.limit,_that.session,_that.ts);case GateWatchdogRow():
return gateWatchdog(_that.key,_that.gate,_that.seconds,_that.ts);case SleepRow():
return sleep(_that.key,_that.seconds,_that.ts);case OverrideRow():
return override(_that.key,_that.reason,_that.ts);case PassRow():
return pass(_that.key,_that.rung,_that.ts,_that.lastFailure);case NoProgressRow():
return noProgress(_that.key,_that.rung,_that.fingerprint,_that.action,_that.ts);case AgentRow():
return agent(_that.launch,_that.key,_that.role,_that.rung,_that.attempt,_that.model,_that.effort,_that.session,_that.subtype,_that.ts,_that.status,_that.turns,_that.durationMs,_that.usage,_that.costUsd,_that.calls,_that.firstContext,_that.peakContext,_that.tools,_that.denials,_that.reconciled);case GateRow():
return gate(_that.gate,_that.ok,_that.exit,_that.summary,_that.seconds,_that.ts,_that.key,_that.packagesRun,_that.packagesCached);case MutationRow():
return mutation(_that.key,_that.hunksTried,_that.survivors,_that.seconds,_that.ts,_that.skipped,_that.notes);case HaltRow():
return halt(_that.where,_that.reason,_that.step,_that.ts,_that.infra);case RulingRow():
return ruling(_that.step,_that.verdict,_that.ts);case VerdictRow():
return verdict(_that.stage,_that.id,_that.refuted,_that.source,_that.ts,_that.category,_that.title,_that.file,_that.rule);case DeferredRow():
return deferred(_that.stage,_that.id,_that.reason,_that.ts,_that.rule,_that.file);case LessonDroppedRow():
return lessonDropped(_that.reason,_that.entry,_that.ts);case RetryRow():
return retry(_that.what,_that.attempts,_that.seconds,_that.ts);case RevertedRow():
return reverted(_that.paths,_that.ts);case RedactedRow():
return redacted(_that.where,_that.names,_that.ts);case AmendmentRow():
return amendment(_that.step,_that.sha,_that.summary,_that.ts);case WarningRow():
return warning(_that.where,_that.message,_that.ts);case UnknownRow():
return unknown(_that.raw,_that.ts);}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( DateTime? ts)?  runStart,TResult? Function( DateTime? ts,  int? exit)?  runEnd,TResult? Function( String key,  DateTime? ts)?  interrupted,TResult? Function( String key,  String role,  int rung,  int attempt,  String model,  String effort,  String session,  String launch,  DateTime? ts)?  launch,TResult? Function( String key,  String role,  String limit,  String session,  DateTime? ts)?  watchdog,TResult? Function( String key,  String gate,  int seconds,  DateTime? ts)?  gateWatchdog,TResult? Function( String key,  int seconds,  DateTime? ts)?  sleep,TResult? Function( String key,  String reason,  DateTime? ts)?  override,TResult? Function( String key,  int rung,  DateTime? ts,  String? lastFailure)?  pass,TResult? Function( String key,  int rung,  String fingerprint,  String action,  DateTime? ts)?  noProgress,TResult? Function( String launch,  String key,  String role,  int rung,  int attempt,  String model,  String effort,  String session,  String subtype,  DateTime? ts,  String? status,  int turns,  int durationMs,  Usage usage,  double costUsd,  int calls,  int firstContext,  int peakContext,  Map<String, int> tools,  List<String> denials,  bool reconciled)?  agent,TResult? Function( String gate,  bool ok,  int exit,  String summary,  int seconds,  DateTime? ts,  String key,  int? packagesRun,  int? packagesCached)?  gate,TResult? Function( String key,  int hunksTried,  int survivors,  int seconds,  DateTime? ts,  int skipped,  List<String> notes)?  mutation,TResult? Function( String where,  String reason,  String step,  DateTime? ts,  bool infra)?  halt,TResult? Function( String step,  String verdict,  DateTime? ts)?  ruling,TResult? Function( String stage,  String id,  bool refuted,  String source,  DateTime? ts,  String category,  String title,  String file,  String rule)?  verdict,TResult? Function( String stage,  String id,  String reason,  DateTime? ts,  String rule,  String file)?  deferred,TResult? Function( String reason,  Map<String, Object?> entry,  DateTime? ts)?  lessonDropped,TResult? Function( String what,  int attempts,  int seconds,  DateTime? ts)?  retry,TResult? Function( List<String> paths,  DateTime? ts)?  reverted,TResult? Function( String where,  List<String> names,  DateTime? ts)?  redacted,TResult? Function( String step,  String sha,  String summary,  DateTime? ts)?  amendment,TResult? Function( String where,  String message,  DateTime? ts)?  warning,TResult? Function( Map<String, Object?> raw,  DateTime? ts)?  unknown,}) {final _that = this;
switch (_that) {
case RunStartRow() when runStart != null:
return runStart(_that.ts);case RunEndRow() when runEnd != null:
return runEnd(_that.ts,_that.exit);case InterruptedRow() when interrupted != null:
return interrupted(_that.key,_that.ts);case LaunchRow() when launch != null:
return launch(_that.key,_that.role,_that.rung,_that.attempt,_that.model,_that.effort,_that.session,_that.launch,_that.ts);case WatchdogRow() when watchdog != null:
return watchdog(_that.key,_that.role,_that.limit,_that.session,_that.ts);case GateWatchdogRow() when gateWatchdog != null:
return gateWatchdog(_that.key,_that.gate,_that.seconds,_that.ts);case SleepRow() when sleep != null:
return sleep(_that.key,_that.seconds,_that.ts);case OverrideRow() when override != null:
return override(_that.key,_that.reason,_that.ts);case PassRow() when pass != null:
return pass(_that.key,_that.rung,_that.ts,_that.lastFailure);case NoProgressRow() when noProgress != null:
return noProgress(_that.key,_that.rung,_that.fingerprint,_that.action,_that.ts);case AgentRow() when agent != null:
return agent(_that.launch,_that.key,_that.role,_that.rung,_that.attempt,_that.model,_that.effort,_that.session,_that.subtype,_that.ts,_that.status,_that.turns,_that.durationMs,_that.usage,_that.costUsd,_that.calls,_that.firstContext,_that.peakContext,_that.tools,_that.denials,_that.reconciled);case GateRow() when gate != null:
return gate(_that.gate,_that.ok,_that.exit,_that.summary,_that.seconds,_that.ts,_that.key,_that.packagesRun,_that.packagesCached);case MutationRow() when mutation != null:
return mutation(_that.key,_that.hunksTried,_that.survivors,_that.seconds,_that.ts,_that.skipped,_that.notes);case HaltRow() when halt != null:
return halt(_that.where,_that.reason,_that.step,_that.ts,_that.infra);case RulingRow() when ruling != null:
return ruling(_that.step,_that.verdict,_that.ts);case VerdictRow() when verdict != null:
return verdict(_that.stage,_that.id,_that.refuted,_that.source,_that.ts,_that.category,_that.title,_that.file,_that.rule);case DeferredRow() when deferred != null:
return deferred(_that.stage,_that.id,_that.reason,_that.ts,_that.rule,_that.file);case LessonDroppedRow() when lessonDropped != null:
return lessonDropped(_that.reason,_that.entry,_that.ts);case RetryRow() when retry != null:
return retry(_that.what,_that.attempts,_that.seconds,_that.ts);case RevertedRow() when reverted != null:
return reverted(_that.paths,_that.ts);case RedactedRow() when redacted != null:
return redacted(_that.where,_that.names,_that.ts);case AmendmentRow() when amendment != null:
return amendment(_that.step,_that.sha,_that.summary,_that.ts);case WarningRow() when warning != null:
return warning(_that.where,_that.message,_that.ts);case UnknownRow() when unknown != null:
return unknown(_that.raw,_that.ts);case _:
  return null;

}
}

}

/// @nodoc


class RunStartRow extends LedgerRow {
  const RunStartRow({this.ts}): super._();
  

@override final  DateTime? ts;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RunStartRowCopyWith<RunStartRow> get copyWith => _$RunStartRowCopyWithImpl<RunStartRow>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is RunStartRow&&(identical(other.ts, ts) || other.ts == ts));
}


@override
int get hashCode {
    return Object.hash(runtimeType,ts);
}

@override
String toString() {
    return 'LedgerRow.runStart(ts: $ts)';
}


}

/// @nodoc
abstract mixin class $RunStartRowCopyWith<$Res> implements $LedgerRowCopyWith<$Res> {
  factory $RunStartRowCopyWith(RunStartRow value, $Res Function(RunStartRow) _then) = _$RunStartRowCopyWithImpl;
@override @useResult
$Res call({
 DateTime? ts
});




}
/// @nodoc
class _$RunStartRowCopyWithImpl<$Res>
    implements $RunStartRowCopyWith<$Res> {
  _$RunStartRowCopyWithImpl(this._self, this._then);

  final RunStartRow _self;
  final $Res Function(RunStartRow) _then;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? ts = freezed,}) {
  return _then(RunStartRow(
ts: freezed == ts ? _self.ts : ts // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

/// @nodoc


class RunEndRow extends LedgerRow {
  const RunEndRow({this.ts, this.exit}): super._();
  

@override final  DateTime? ts;
 final  int? exit;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RunEndRowCopyWith<RunEndRow> get copyWith => _$RunEndRowCopyWithImpl<RunEndRow>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is RunEndRow&&(identical(other.ts, ts) || other.ts == ts)&&(identical(other.exit, exit) || other.exit == exit));
}


@override
int get hashCode {
    return Object.hash(runtimeType,ts,exit);
}

@override
String toString() {
    return 'LedgerRow.runEnd(ts: $ts, exit: $exit)';
}


}

/// @nodoc
abstract mixin class $RunEndRowCopyWith<$Res> implements $LedgerRowCopyWith<$Res> {
  factory $RunEndRowCopyWith(RunEndRow value, $Res Function(RunEndRow) _then) = _$RunEndRowCopyWithImpl;
@override @useResult
$Res call({
 DateTime? ts, int? exit
});




}
/// @nodoc
class _$RunEndRowCopyWithImpl<$Res>
    implements $RunEndRowCopyWith<$Res> {
  _$RunEndRowCopyWithImpl(this._self, this._then);

  final RunEndRow _self;
  final $Res Function(RunEndRow) _then;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? ts = freezed,Object? exit = freezed,}) {
  return _then(RunEndRow(
ts: freezed == ts ? _self.ts : ts // ignore: cast_nullable_to_non_nullable
as DateTime?,exit: freezed == exit ? _self.exit : exit // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}


}

/// @nodoc


class InterruptedRow extends LedgerRow {
  const InterruptedRow({required this.key, this.ts}): super._();
  

 final  String key;
@override final  DateTime? ts;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$InterruptedRowCopyWith<InterruptedRow> get copyWith => _$InterruptedRowCopyWithImpl<InterruptedRow>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is InterruptedRow&&(identical(other.key, key) || other.key == key)&&(identical(other.ts, ts) || other.ts == ts));
}


@override
int get hashCode {
    return Object.hash(runtimeType,key,ts);
}

@override
String toString() {
    return 'LedgerRow.interrupted(key: $key, ts: $ts)';
}


}

/// @nodoc
abstract mixin class $InterruptedRowCopyWith<$Res> implements $LedgerRowCopyWith<$Res> {
  factory $InterruptedRowCopyWith(InterruptedRow value, $Res Function(InterruptedRow) _then) = _$InterruptedRowCopyWithImpl;
@override @useResult
$Res call({
 String key, DateTime? ts
});




}
/// @nodoc
class _$InterruptedRowCopyWithImpl<$Res>
    implements $InterruptedRowCopyWith<$Res> {
  _$InterruptedRowCopyWithImpl(this._self, this._then);

  final InterruptedRow _self;
  final $Res Function(InterruptedRow) _then;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? key = null,Object? ts = freezed,}) {
  return _then(InterruptedRow(
key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,ts: freezed == ts ? _self.ts : ts // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

/// @nodoc


class LaunchRow extends LedgerRow {
  const LaunchRow({required this.key, required this.role, required this.rung, required this.attempt, required this.model, required this.effort, required this.session, required this.launch, this.ts}): super._();
  

 final  String key;
 final  String role;
 final  int rung;
 final  int attempt;
 final  String model;
 final  String effort;
 final  String session;
 final  String launch;
@override final  DateTime? ts;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LaunchRowCopyWith<LaunchRow> get copyWith => _$LaunchRowCopyWithImpl<LaunchRow>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is LaunchRow&&(identical(other.key, key) || other.key == key)&&(identical(other.role, role) || other.role == role)&&(identical(other.rung, rung) || other.rung == rung)&&(identical(other.attempt, attempt) || other.attempt == attempt)&&(identical(other.model, model) || other.model == model)&&(identical(other.effort, effort) || other.effort == effort)&&(identical(other.session, session) || other.session == session)&&(identical(other.launch, launch) || other.launch == launch)&&(identical(other.ts, ts) || other.ts == ts));
}


@override
int get hashCode {
    return Object.hash(runtimeType,key,role,rung,attempt,model,effort,session,launch,ts);
}

@override
String toString() {
    return 'LedgerRow.launch(key: $key, role: $role, rung: $rung, attempt: $attempt, model: $model, effort: $effort, session: $session, launch: $launch, ts: $ts)';
}


}

/// @nodoc
abstract mixin class $LaunchRowCopyWith<$Res> implements $LedgerRowCopyWith<$Res> {
  factory $LaunchRowCopyWith(LaunchRow value, $Res Function(LaunchRow) _then) = _$LaunchRowCopyWithImpl;
@override @useResult
$Res call({
 String key, String role, int rung, int attempt, String model, String effort, String session, String launch, DateTime? ts
});




}
/// @nodoc
class _$LaunchRowCopyWithImpl<$Res>
    implements $LaunchRowCopyWith<$Res> {
  _$LaunchRowCopyWithImpl(this._self, this._then);

  final LaunchRow _self;
  final $Res Function(LaunchRow) _then;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? key = null,Object? role = null,Object? rung = null,Object? attempt = null,Object? model = null,Object? effort = null,Object? session = null,Object? launch = null,Object? ts = freezed,}) {
  return _then(LaunchRow(
key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,role: null == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as String,rung: null == rung ? _self.rung : rung // ignore: cast_nullable_to_non_nullable
as int,attempt: null == attempt ? _self.attempt : attempt // ignore: cast_nullable_to_non_nullable
as int,model: null == model ? _self.model : model // ignore: cast_nullable_to_non_nullable
as String,effort: null == effort ? _self.effort : effort // ignore: cast_nullable_to_non_nullable
as String,session: null == session ? _self.session : session // ignore: cast_nullable_to_non_nullable
as String,launch: null == launch ? _self.launch : launch // ignore: cast_nullable_to_non_nullable
as String,ts: freezed == ts ? _self.ts : ts // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

/// @nodoc


class WatchdogRow extends LedgerRow {
  const WatchdogRow({required this.key, required this.role, required this.limit, required this.session, this.ts}): super._();
  

 final  String key;
 final  String role;
 final  String limit;
 final  String session;
@override final  DateTime? ts;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$WatchdogRowCopyWith<WatchdogRow> get copyWith => _$WatchdogRowCopyWithImpl<WatchdogRow>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is WatchdogRow&&(identical(other.key, key) || other.key == key)&&(identical(other.role, role) || other.role == role)&&(identical(other.limit, limit) || other.limit == limit)&&(identical(other.session, session) || other.session == session)&&(identical(other.ts, ts) || other.ts == ts));
}


@override
int get hashCode {
    return Object.hash(runtimeType,key,role,limit,session,ts);
}

@override
String toString() {
    return 'LedgerRow.watchdog(key: $key, role: $role, limit: $limit, session: $session, ts: $ts)';
}


}

/// @nodoc
abstract mixin class $WatchdogRowCopyWith<$Res> implements $LedgerRowCopyWith<$Res> {
  factory $WatchdogRowCopyWith(WatchdogRow value, $Res Function(WatchdogRow) _then) = _$WatchdogRowCopyWithImpl;
@override @useResult
$Res call({
 String key, String role, String limit, String session, DateTime? ts
});




}
/// @nodoc
class _$WatchdogRowCopyWithImpl<$Res>
    implements $WatchdogRowCopyWith<$Res> {
  _$WatchdogRowCopyWithImpl(this._self, this._then);

  final WatchdogRow _self;
  final $Res Function(WatchdogRow) _then;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? key = null,Object? role = null,Object? limit = null,Object? session = null,Object? ts = freezed,}) {
  return _then(WatchdogRow(
key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,role: null == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as String,limit: null == limit ? _self.limit : limit // ignore: cast_nullable_to_non_nullable
as String,session: null == session ? _self.session : session // ignore: cast_nullable_to_non_nullable
as String,ts: freezed == ts ? _self.ts : ts // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

/// @nodoc


class GateWatchdogRow extends LedgerRow {
  const GateWatchdogRow({required this.key, required this.gate, required this.seconds, this.ts}): super._();
  

 final  String key;
 final  String gate;
 final  int seconds;
@override final  DateTime? ts;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$GateWatchdogRowCopyWith<GateWatchdogRow> get copyWith => _$GateWatchdogRowCopyWithImpl<GateWatchdogRow>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is GateWatchdogRow&&(identical(other.key, key) || other.key == key)&&(identical(other.gate, gate) || other.gate == gate)&&(identical(other.seconds, seconds) || other.seconds == seconds)&&(identical(other.ts, ts) || other.ts == ts));
}


@override
int get hashCode {
    return Object.hash(runtimeType,key,gate,seconds,ts);
}

@override
String toString() {
    return 'LedgerRow.gateWatchdog(key: $key, gate: $gate, seconds: $seconds, ts: $ts)';
}


}

/// @nodoc
abstract mixin class $GateWatchdogRowCopyWith<$Res> implements $LedgerRowCopyWith<$Res> {
  factory $GateWatchdogRowCopyWith(GateWatchdogRow value, $Res Function(GateWatchdogRow) _then) = _$GateWatchdogRowCopyWithImpl;
@override @useResult
$Res call({
 String key, String gate, int seconds, DateTime? ts
});




}
/// @nodoc
class _$GateWatchdogRowCopyWithImpl<$Res>
    implements $GateWatchdogRowCopyWith<$Res> {
  _$GateWatchdogRowCopyWithImpl(this._self, this._then);

  final GateWatchdogRow _self;
  final $Res Function(GateWatchdogRow) _then;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? key = null,Object? gate = null,Object? seconds = null,Object? ts = freezed,}) {
  return _then(GateWatchdogRow(
key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,gate: null == gate ? _self.gate : gate // ignore: cast_nullable_to_non_nullable
as String,seconds: null == seconds ? _self.seconds : seconds // ignore: cast_nullable_to_non_nullable
as int,ts: freezed == ts ? _self.ts : ts // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

/// @nodoc


class SleepRow extends LedgerRow {
  const SleepRow({required this.key, required this.seconds, this.ts}): super._();
  

 final  String key;
 final  int seconds;
@override final  DateTime? ts;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SleepRowCopyWith<SleepRow> get copyWith => _$SleepRowCopyWithImpl<SleepRow>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is SleepRow&&(identical(other.key, key) || other.key == key)&&(identical(other.seconds, seconds) || other.seconds == seconds)&&(identical(other.ts, ts) || other.ts == ts));
}


@override
int get hashCode {
    return Object.hash(runtimeType,key,seconds,ts);
}

@override
String toString() {
    return 'LedgerRow.sleep(key: $key, seconds: $seconds, ts: $ts)';
}


}

/// @nodoc
abstract mixin class $SleepRowCopyWith<$Res> implements $LedgerRowCopyWith<$Res> {
  factory $SleepRowCopyWith(SleepRow value, $Res Function(SleepRow) _then) = _$SleepRowCopyWithImpl;
@override @useResult
$Res call({
 String key, int seconds, DateTime? ts
});




}
/// @nodoc
class _$SleepRowCopyWithImpl<$Res>
    implements $SleepRowCopyWith<$Res> {
  _$SleepRowCopyWithImpl(this._self, this._then);

  final SleepRow _self;
  final $Res Function(SleepRow) _then;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? key = null,Object? seconds = null,Object? ts = freezed,}) {
  return _then(SleepRow(
key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,seconds: null == seconds ? _self.seconds : seconds // ignore: cast_nullable_to_non_nullable
as int,ts: freezed == ts ? _self.ts : ts // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

/// @nodoc


class OverrideRow extends LedgerRow {
  const OverrideRow({required this.key, required this.reason, this.ts}): super._();
  

 final  String key;
 final  String reason;
@override final  DateTime? ts;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$OverrideRowCopyWith<OverrideRow> get copyWith => _$OverrideRowCopyWithImpl<OverrideRow>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is OverrideRow&&(identical(other.key, key) || other.key == key)&&(identical(other.reason, reason) || other.reason == reason)&&(identical(other.ts, ts) || other.ts == ts));
}


@override
int get hashCode {
    return Object.hash(runtimeType,key,reason,ts);
}

@override
String toString() {
    return 'LedgerRow.override(key: $key, reason: $reason, ts: $ts)';
}


}

/// @nodoc
abstract mixin class $OverrideRowCopyWith<$Res> implements $LedgerRowCopyWith<$Res> {
  factory $OverrideRowCopyWith(OverrideRow value, $Res Function(OverrideRow) _then) = _$OverrideRowCopyWithImpl;
@override @useResult
$Res call({
 String key, String reason, DateTime? ts
});




}
/// @nodoc
class _$OverrideRowCopyWithImpl<$Res>
    implements $OverrideRowCopyWith<$Res> {
  _$OverrideRowCopyWithImpl(this._self, this._then);

  final OverrideRow _self;
  final $Res Function(OverrideRow) _then;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? key = null,Object? reason = null,Object? ts = freezed,}) {
  return _then(OverrideRow(
key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,reason: null == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String,ts: freezed == ts ? _self.ts : ts // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

/// @nodoc


class PassRow extends LedgerRow {
  const PassRow({required this.key, required this.rung, this.ts, this.lastFailure}): super._();
  

 final  String key;
 final  int rung;
@override final  DateTime? ts;
 final  String? lastFailure;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PassRowCopyWith<PassRow> get copyWith => _$PassRowCopyWithImpl<PassRow>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PassRow&&(identical(other.key, key) || other.key == key)&&(identical(other.rung, rung) || other.rung == rung)&&(identical(other.ts, ts) || other.ts == ts)&&(identical(other.lastFailure, lastFailure) || other.lastFailure == lastFailure));
}


@override
int get hashCode {
    return Object.hash(runtimeType,key,rung,ts,lastFailure);
}

@override
String toString() {
    return 'LedgerRow.pass(key: $key, rung: $rung, ts: $ts, lastFailure: $lastFailure)';
}


}

/// @nodoc
abstract mixin class $PassRowCopyWith<$Res> implements $LedgerRowCopyWith<$Res> {
  factory $PassRowCopyWith(PassRow value, $Res Function(PassRow) _then) = _$PassRowCopyWithImpl;
@override @useResult
$Res call({
 String key, int rung, DateTime? ts, String? lastFailure
});




}
/// @nodoc
class _$PassRowCopyWithImpl<$Res>
    implements $PassRowCopyWith<$Res> {
  _$PassRowCopyWithImpl(this._self, this._then);

  final PassRow _self;
  final $Res Function(PassRow) _then;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? key = null,Object? rung = null,Object? ts = freezed,Object? lastFailure = freezed,}) {
  return _then(PassRow(
key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,rung: null == rung ? _self.rung : rung // ignore: cast_nullable_to_non_nullable
as int,ts: freezed == ts ? _self.ts : ts // ignore: cast_nullable_to_non_nullable
as DateTime?,lastFailure: freezed == lastFailure ? _self.lastFailure : lastFailure // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

/// @nodoc


class NoProgressRow extends LedgerRow {
  const NoProgressRow({required this.key, required this.rung, required this.fingerprint, required this.action, this.ts}): super._();
  

 final  String key;
 final  int rung;
 final  String fingerprint;
 final  String action;
@override final  DateTime? ts;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$NoProgressRowCopyWith<NoProgressRow> get copyWith => _$NoProgressRowCopyWithImpl<NoProgressRow>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is NoProgressRow&&(identical(other.key, key) || other.key == key)&&(identical(other.rung, rung) || other.rung == rung)&&(identical(other.fingerprint, fingerprint) || other.fingerprint == fingerprint)&&(identical(other.action, action) || other.action == action)&&(identical(other.ts, ts) || other.ts == ts));
}


@override
int get hashCode {
    return Object.hash(runtimeType,key,rung,fingerprint,action,ts);
}

@override
String toString() {
    return 'LedgerRow.noProgress(key: $key, rung: $rung, fingerprint: $fingerprint, action: $action, ts: $ts)';
}


}

/// @nodoc
abstract mixin class $NoProgressRowCopyWith<$Res> implements $LedgerRowCopyWith<$Res> {
  factory $NoProgressRowCopyWith(NoProgressRow value, $Res Function(NoProgressRow) _then) = _$NoProgressRowCopyWithImpl;
@override @useResult
$Res call({
 String key, int rung, String fingerprint, String action, DateTime? ts
});




}
/// @nodoc
class _$NoProgressRowCopyWithImpl<$Res>
    implements $NoProgressRowCopyWith<$Res> {
  _$NoProgressRowCopyWithImpl(this._self, this._then);

  final NoProgressRow _self;
  final $Res Function(NoProgressRow) _then;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? key = null,Object? rung = null,Object? fingerprint = null,Object? action = null,Object? ts = freezed,}) {
  return _then(NoProgressRow(
key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,rung: null == rung ? _self.rung : rung // ignore: cast_nullable_to_non_nullable
as int,fingerprint: null == fingerprint ? _self.fingerprint : fingerprint // ignore: cast_nullable_to_non_nullable
as String,action: null == action ? _self.action : action // ignore: cast_nullable_to_non_nullable
as String,ts: freezed == ts ? _self.ts : ts // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

/// @nodoc


class AgentRow extends LedgerRow {
  const AgentRow({required this.launch, required this.key, required this.role, required this.rung, required this.attempt, required this.model, required this.effort, required this.session, required this.subtype, this.ts, this.status, this.turns = 0, this.durationMs = 0, this.usage = const Usage(), this.costUsd = 0, this.calls = 0, this.firstContext = 0, this.peakContext = 0,  Map<String, int> tools = const <String, int>{},  List<String> denials = const <String>[], this.reconciled = false}): _tools = tools,_denials = denials,super._();
  

 final  String launch;
 final  String key;
 final  String role;
 final  int rung;
 final  int attempt;
 final  String model;
 final  String effort;
 final  String session;
 final  String subtype;
@override final  DateTime? ts;
 final  String? status;
@JsonKey() final  int turns;
@JsonKey() final  int durationMs;
@JsonKey() final  Usage usage;
@JsonKey() final  double costUsd;
@JsonKey() final  int calls;
@JsonKey() final  int firstContext;
@JsonKey() final  int peakContext;
 final  Map<String, int> _tools;
@JsonKey() Map<String, int> get tools {
  if (_tools is EqualUnmodifiableMapView) return _tools;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_tools);
}

 final  List<String> _denials;
@JsonKey() List<String> get denials {
  if (_denials is EqualUnmodifiableListView) return _denials;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_denials);
}

@JsonKey() final  bool reconciled;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AgentRowCopyWith<AgentRow> get copyWith => _$AgentRowCopyWithImpl<AgentRow>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is AgentRow&&(identical(other.launch, launch) || other.launch == launch)&&(identical(other.key, key) || other.key == key)&&(identical(other.role, role) || other.role == role)&&(identical(other.rung, rung) || other.rung == rung)&&(identical(other.attempt, attempt) || other.attempt == attempt)&&(identical(other.model, model) || other.model == model)&&(identical(other.effort, effort) || other.effort == effort)&&(identical(other.session, session) || other.session == session)&&(identical(other.subtype, subtype) || other.subtype == subtype)&&(identical(other.ts, ts) || other.ts == ts)&&(identical(other.status, status) || other.status == status)&&(identical(other.turns, turns) || other.turns == turns)&&(identical(other.durationMs, durationMs) || other.durationMs == durationMs)&&(identical(other.usage, usage) || other.usage == usage)&&(identical(other.costUsd, costUsd) || other.costUsd == costUsd)&&(identical(other.calls, calls) || other.calls == calls)&&(identical(other.firstContext, firstContext) || other.firstContext == firstContext)&&(identical(other.peakContext, peakContext) || other.peakContext == peakContext)&&const DeepCollectionEquality().equals(other.tools, _tools)&&const DeepCollectionEquality().equals(other.denials, _denials)&&(identical(other.reconciled, reconciled) || other.reconciled == reconciled));
}


@override
int get hashCode {
    return Object.hashAll([runtimeType,launch,key,role,rung,attempt,model,effort,session,subtype,ts,status,turns,durationMs,usage,costUsd,calls,firstContext,peakContext,const DeepCollectionEquality().hash(_tools),const DeepCollectionEquality().hash(_denials),reconciled]);
}

@override
String toString() {
    return 'LedgerRow.agent(launch: $launch, key: $key, role: $role, rung: $rung, attempt: $attempt, model: $model, effort: $effort, session: $session, subtype: $subtype, ts: $ts, status: $status, turns: $turns, durationMs: $durationMs, usage: $usage, costUsd: $costUsd, calls: $calls, firstContext: $firstContext, peakContext: $peakContext, tools: $tools, denials: $denials, reconciled: $reconciled)';
}


}

/// @nodoc
abstract mixin class $AgentRowCopyWith<$Res> implements $LedgerRowCopyWith<$Res> {
  factory $AgentRowCopyWith(AgentRow value, $Res Function(AgentRow) _then) = _$AgentRowCopyWithImpl;
@override @useResult
$Res call({
 String launch, String key, String role, int rung, int attempt, String model, String effort, String session, String subtype, DateTime? ts, String? status, int turns, int durationMs, Usage usage, double costUsd, int calls, int firstContext, int peakContext, Map<String, int> tools, List<String> denials, bool reconciled
});




}
/// @nodoc
class _$AgentRowCopyWithImpl<$Res>
    implements $AgentRowCopyWith<$Res> {
  _$AgentRowCopyWithImpl(this._self, this._then);

  final AgentRow _self;
  final $Res Function(AgentRow) _then;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? launch = null,Object? key = null,Object? role = null,Object? rung = null,Object? attempt = null,Object? model = null,Object? effort = null,Object? session = null,Object? subtype = null,Object? ts = freezed,Object? status = freezed,Object? turns = null,Object? durationMs = null,Object? usage = null,Object? costUsd = null,Object? calls = null,Object? firstContext = null,Object? peakContext = null,Object? tools = null,Object? denials = null,Object? reconciled = null,}) {
  return _then(AgentRow(
launch: null == launch ? _self.launch : launch // ignore: cast_nullable_to_non_nullable
as String,key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,role: null == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as String,rung: null == rung ? _self.rung : rung // ignore: cast_nullable_to_non_nullable
as int,attempt: null == attempt ? _self.attempt : attempt // ignore: cast_nullable_to_non_nullable
as int,model: null == model ? _self.model : model // ignore: cast_nullable_to_non_nullable
as String,effort: null == effort ? _self.effort : effort // ignore: cast_nullable_to_non_nullable
as String,session: null == session ? _self.session : session // ignore: cast_nullable_to_non_nullable
as String,subtype: null == subtype ? _self.subtype : subtype // ignore: cast_nullable_to_non_nullable
as String,ts: freezed == ts ? _self.ts : ts // ignore: cast_nullable_to_non_nullable
as DateTime?,status: freezed == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String?,turns: null == turns ? _self.turns : turns // ignore: cast_nullable_to_non_nullable
as int,durationMs: null == durationMs ? _self.durationMs : durationMs // ignore: cast_nullable_to_non_nullable
as int,usage: null == usage ? _self.usage : usage // ignore: cast_nullable_to_non_nullable
as Usage,costUsd: null == costUsd ? _self.costUsd : costUsd // ignore: cast_nullable_to_non_nullable
as double,calls: null == calls ? _self.calls : calls // ignore: cast_nullable_to_non_nullable
as int,firstContext: null == firstContext ? _self.firstContext : firstContext // ignore: cast_nullable_to_non_nullable
as int,peakContext: null == peakContext ? _self.peakContext : peakContext // ignore: cast_nullable_to_non_nullable
as int,tools: null == tools ? _self._tools : tools // ignore: cast_nullable_to_non_nullable
as Map<String, int>,denials: null == denials ? _self._denials : denials // ignore: cast_nullable_to_non_nullable
as List<String>,reconciled: null == reconciled ? _self.reconciled : reconciled // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc


class GateRow extends LedgerRow {
  const GateRow({required this.gate, required this.ok, required this.exit, required this.summary, required this.seconds, this.ts, this.key = '', this.packagesRun, this.packagesCached}): super._();
  

 final  String gate;
 final  bool ok;
 final  int exit;
 final  String summary;
 final  int seconds;
@override final  DateTime? ts;
@JsonKey() final  String key;
 final  int? packagesRun;
 final  int? packagesCached;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$GateRowCopyWith<GateRow> get copyWith => _$GateRowCopyWithImpl<GateRow>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is GateRow&&(identical(other.gate, gate) || other.gate == gate)&&(identical(other.ok, ok) || other.ok == ok)&&(identical(other.exit, exit) || other.exit == exit)&&(identical(other.summary, summary) || other.summary == summary)&&(identical(other.seconds, seconds) || other.seconds == seconds)&&(identical(other.ts, ts) || other.ts == ts)&&(identical(other.key, key) || other.key == key)&&(identical(other.packagesRun, packagesRun) || other.packagesRun == packagesRun)&&(identical(other.packagesCached, packagesCached) || other.packagesCached == packagesCached));
}


@override
int get hashCode {
    return Object.hash(runtimeType,gate,ok,exit,summary,seconds,ts,key,packagesRun,packagesCached);
}

@override
String toString() {
    return 'LedgerRow.gate(gate: $gate, ok: $ok, exit: $exit, summary: $summary, seconds: $seconds, ts: $ts, key: $key, packagesRun: $packagesRun, packagesCached: $packagesCached)';
}


}

/// @nodoc
abstract mixin class $GateRowCopyWith<$Res> implements $LedgerRowCopyWith<$Res> {
  factory $GateRowCopyWith(GateRow value, $Res Function(GateRow) _then) = _$GateRowCopyWithImpl;
@override @useResult
$Res call({
 String gate, bool ok, int exit, String summary, int seconds, DateTime? ts, String key, int? packagesRun, int? packagesCached
});




}
/// @nodoc
class _$GateRowCopyWithImpl<$Res>
    implements $GateRowCopyWith<$Res> {
  _$GateRowCopyWithImpl(this._self, this._then);

  final GateRow _self;
  final $Res Function(GateRow) _then;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? gate = null,Object? ok = null,Object? exit = null,Object? summary = null,Object? seconds = null,Object? ts = freezed,Object? key = null,Object? packagesRun = freezed,Object? packagesCached = freezed,}) {
  return _then(GateRow(
gate: null == gate ? _self.gate : gate // ignore: cast_nullable_to_non_nullable
as String,ok: null == ok ? _self.ok : ok // ignore: cast_nullable_to_non_nullable
as bool,exit: null == exit ? _self.exit : exit // ignore: cast_nullable_to_non_nullable
as int,summary: null == summary ? _self.summary : summary // ignore: cast_nullable_to_non_nullable
as String,seconds: null == seconds ? _self.seconds : seconds // ignore: cast_nullable_to_non_nullable
as int,ts: freezed == ts ? _self.ts : ts // ignore: cast_nullable_to_non_nullable
as DateTime?,key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,packagesRun: freezed == packagesRun ? _self.packagesRun : packagesRun // ignore: cast_nullable_to_non_nullable
as int?,packagesCached: freezed == packagesCached ? _self.packagesCached : packagesCached // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}


}

/// @nodoc


class MutationRow extends LedgerRow {
  const MutationRow({required this.key, required this.hunksTried, required this.survivors, required this.seconds, this.ts, this.skipped = 0,  List<String> notes = const <String>[]}): _notes = notes,super._();
  

 final  String key;
 final  int hunksTried;
 final  int survivors;
 final  int seconds;
@override final  DateTime? ts;
@JsonKey() final  int skipped;
 final  List<String> _notes;
@JsonKey() List<String> get notes {
  if (_notes is EqualUnmodifiableListView) return _notes;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_notes);
}


/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MutationRowCopyWith<MutationRow> get copyWith => _$MutationRowCopyWithImpl<MutationRow>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is MutationRow&&(identical(other.key, key) || other.key == key)&&(identical(other.hunksTried, hunksTried) || other.hunksTried == hunksTried)&&(identical(other.survivors, survivors) || other.survivors == survivors)&&(identical(other.seconds, seconds) || other.seconds == seconds)&&(identical(other.ts, ts) || other.ts == ts)&&(identical(other.skipped, skipped) || other.skipped == skipped)&&const DeepCollectionEquality().equals(other.notes, _notes));
}


@override
int get hashCode {
    return Object.hash(runtimeType,key,hunksTried,survivors,seconds,ts,skipped,const DeepCollectionEquality().hash(_notes));
}

@override
String toString() {
    return 'LedgerRow.mutation(key: $key, hunksTried: $hunksTried, survivors: $survivors, seconds: $seconds, ts: $ts, skipped: $skipped, notes: $notes)';
}


}

/// @nodoc
abstract mixin class $MutationRowCopyWith<$Res> implements $LedgerRowCopyWith<$Res> {
  factory $MutationRowCopyWith(MutationRow value, $Res Function(MutationRow) _then) = _$MutationRowCopyWithImpl;
@override @useResult
$Res call({
 String key, int hunksTried, int survivors, int seconds, DateTime? ts, int skipped, List<String> notes
});




}
/// @nodoc
class _$MutationRowCopyWithImpl<$Res>
    implements $MutationRowCopyWith<$Res> {
  _$MutationRowCopyWithImpl(this._self, this._then);

  final MutationRow _self;
  final $Res Function(MutationRow) _then;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? key = null,Object? hunksTried = null,Object? survivors = null,Object? seconds = null,Object? ts = freezed,Object? skipped = null,Object? notes = null,}) {
  return _then(MutationRow(
key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,hunksTried: null == hunksTried ? _self.hunksTried : hunksTried // ignore: cast_nullable_to_non_nullable
as int,survivors: null == survivors ? _self.survivors : survivors // ignore: cast_nullable_to_non_nullable
as int,seconds: null == seconds ? _self.seconds : seconds // ignore: cast_nullable_to_non_nullable
as int,ts: freezed == ts ? _self.ts : ts // ignore: cast_nullable_to_non_nullable
as DateTime?,skipped: null == skipped ? _self.skipped : skipped // ignore: cast_nullable_to_non_nullable
as int,notes: null == notes ? _self._notes : notes // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}


}

/// @nodoc


class HaltRow extends LedgerRow {
  const HaltRow({required this.where, required this.reason, required this.step, this.ts, this.infra = false}): super._();
  

 final  String where;
 final  String reason;
 final  String step;
@override final  DateTime? ts;
@JsonKey() final  bool infra;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$HaltRowCopyWith<HaltRow> get copyWith => _$HaltRowCopyWithImpl<HaltRow>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is HaltRow&&(identical(other.where, where) || other.where == where)&&(identical(other.reason, reason) || other.reason == reason)&&(identical(other.step, step) || other.step == step)&&(identical(other.ts, ts) || other.ts == ts)&&(identical(other.infra, infra) || other.infra == infra));
}


@override
int get hashCode {
    return Object.hash(runtimeType,where,reason,step,ts,infra);
}

@override
String toString() {
    return 'LedgerRow.halt(where: $where, reason: $reason, step: $step, ts: $ts, infra: $infra)';
}


}

/// @nodoc
abstract mixin class $HaltRowCopyWith<$Res> implements $LedgerRowCopyWith<$Res> {
  factory $HaltRowCopyWith(HaltRow value, $Res Function(HaltRow) _then) = _$HaltRowCopyWithImpl;
@override @useResult
$Res call({
 String where, String reason, String step, DateTime? ts, bool infra
});




}
/// @nodoc
class _$HaltRowCopyWithImpl<$Res>
    implements $HaltRowCopyWith<$Res> {
  _$HaltRowCopyWithImpl(this._self, this._then);

  final HaltRow _self;
  final $Res Function(HaltRow) _then;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? where = null,Object? reason = null,Object? step = null,Object? ts = freezed,Object? infra = null,}) {
  return _then(HaltRow(
where: null == where ? _self.where : where // ignore: cast_nullable_to_non_nullable
as String,reason: null == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String,step: null == step ? _self.step : step // ignore: cast_nullable_to_non_nullable
as String,ts: freezed == ts ? _self.ts : ts // ignore: cast_nullable_to_non_nullable
as DateTime?,infra: null == infra ? _self.infra : infra // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc


class RulingRow extends LedgerRow {
  const RulingRow({required this.step, required this.verdict, this.ts}): super._();
  

 final  String step;
 final  String verdict;
@override final  DateTime? ts;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RulingRowCopyWith<RulingRow> get copyWith => _$RulingRowCopyWithImpl<RulingRow>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is RulingRow&&(identical(other.step, step) || other.step == step)&&(identical(other.verdict, verdict) || other.verdict == verdict)&&(identical(other.ts, ts) || other.ts == ts));
}


@override
int get hashCode {
    return Object.hash(runtimeType,step,verdict,ts);
}

@override
String toString() {
    return 'LedgerRow.ruling(step: $step, verdict: $verdict, ts: $ts)';
}


}

/// @nodoc
abstract mixin class $RulingRowCopyWith<$Res> implements $LedgerRowCopyWith<$Res> {
  factory $RulingRowCopyWith(RulingRow value, $Res Function(RulingRow) _then) = _$RulingRowCopyWithImpl;
@override @useResult
$Res call({
 String step, String verdict, DateTime? ts
});




}
/// @nodoc
class _$RulingRowCopyWithImpl<$Res>
    implements $RulingRowCopyWith<$Res> {
  _$RulingRowCopyWithImpl(this._self, this._then);

  final RulingRow _self;
  final $Res Function(RulingRow) _then;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? step = null,Object? verdict = null,Object? ts = freezed,}) {
  return _then(RulingRow(
step: null == step ? _self.step : step // ignore: cast_nullable_to_non_nullable
as String,verdict: null == verdict ? _self.verdict : verdict // ignore: cast_nullable_to_non_nullable
as String,ts: freezed == ts ? _self.ts : ts // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

/// @nodoc


class VerdictRow extends LedgerRow {
  const VerdictRow({required this.stage, required this.id, required this.refuted, required this.source, this.ts, this.category = '', this.title = '', this.file = '', this.rule = ''}): super._();
  

 final  String stage;
 final  String id;
 final  bool refuted;
 final  String source;
@override final  DateTime? ts;
@JsonKey() final  String category;
@JsonKey() final  String title;
@JsonKey() final  String file;
@JsonKey() final  String rule;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$VerdictRowCopyWith<VerdictRow> get copyWith => _$VerdictRowCopyWithImpl<VerdictRow>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is VerdictRow&&(identical(other.stage, stage) || other.stage == stage)&&(identical(other.id, id) || other.id == id)&&(identical(other.refuted, refuted) || other.refuted == refuted)&&(identical(other.source, source) || other.source == source)&&(identical(other.ts, ts) || other.ts == ts)&&(identical(other.category, category) || other.category == category)&&(identical(other.title, title) || other.title == title)&&(identical(other.file, file) || other.file == file)&&(identical(other.rule, rule) || other.rule == rule));
}


@override
int get hashCode {
    return Object.hash(runtimeType,stage,id,refuted,source,ts,category,title,file,rule);
}

@override
String toString() {
    return 'LedgerRow.verdict(stage: $stage, id: $id, refuted: $refuted, source: $source, ts: $ts, category: $category, title: $title, file: $file, rule: $rule)';
}


}

/// @nodoc
abstract mixin class $VerdictRowCopyWith<$Res> implements $LedgerRowCopyWith<$Res> {
  factory $VerdictRowCopyWith(VerdictRow value, $Res Function(VerdictRow) _then) = _$VerdictRowCopyWithImpl;
@override @useResult
$Res call({
 String stage, String id, bool refuted, String source, DateTime? ts, String category, String title, String file, String rule
});




}
/// @nodoc
class _$VerdictRowCopyWithImpl<$Res>
    implements $VerdictRowCopyWith<$Res> {
  _$VerdictRowCopyWithImpl(this._self, this._then);

  final VerdictRow _self;
  final $Res Function(VerdictRow) _then;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? stage = null,Object? id = null,Object? refuted = null,Object? source = null,Object? ts = freezed,Object? category = null,Object? title = null,Object? file = null,Object? rule = null,}) {
  return _then(VerdictRow(
stage: null == stage ? _self.stage : stage // ignore: cast_nullable_to_non_nullable
as String,id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,refuted: null == refuted ? _self.refuted : refuted // ignore: cast_nullable_to_non_nullable
as bool,source: null == source ? _self.source : source // ignore: cast_nullable_to_non_nullable
as String,ts: freezed == ts ? _self.ts : ts // ignore: cast_nullable_to_non_nullable
as DateTime?,category: null == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,file: null == file ? _self.file : file // ignore: cast_nullable_to_non_nullable
as String,rule: null == rule ? _self.rule : rule // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class DeferredRow extends LedgerRow {
  const DeferredRow({required this.stage, required this.id, required this.reason, this.ts, this.rule = '', this.file = ''}): super._();
  

 final  String stage;
 final  String id;
 final  String reason;
@override final  DateTime? ts;
@JsonKey() final  String rule;
@JsonKey() final  String file;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$DeferredRowCopyWith<DeferredRow> get copyWith => _$DeferredRowCopyWithImpl<DeferredRow>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is DeferredRow&&(identical(other.stage, stage) || other.stage == stage)&&(identical(other.id, id) || other.id == id)&&(identical(other.reason, reason) || other.reason == reason)&&(identical(other.ts, ts) || other.ts == ts)&&(identical(other.rule, rule) || other.rule == rule)&&(identical(other.file, file) || other.file == file));
}


@override
int get hashCode {
    return Object.hash(runtimeType,stage,id,reason,ts,rule,file);
}

@override
String toString() {
    return 'LedgerRow.deferred(stage: $stage, id: $id, reason: $reason, ts: $ts, rule: $rule, file: $file)';
}


}

/// @nodoc
abstract mixin class $DeferredRowCopyWith<$Res> implements $LedgerRowCopyWith<$Res> {
  factory $DeferredRowCopyWith(DeferredRow value, $Res Function(DeferredRow) _then) = _$DeferredRowCopyWithImpl;
@override @useResult
$Res call({
 String stage, String id, String reason, DateTime? ts, String rule, String file
});




}
/// @nodoc
class _$DeferredRowCopyWithImpl<$Res>
    implements $DeferredRowCopyWith<$Res> {
  _$DeferredRowCopyWithImpl(this._self, this._then);

  final DeferredRow _self;
  final $Res Function(DeferredRow) _then;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? stage = null,Object? id = null,Object? reason = null,Object? ts = freezed,Object? rule = null,Object? file = null,}) {
  return _then(DeferredRow(
stage: null == stage ? _self.stage : stage // ignore: cast_nullable_to_non_nullable
as String,id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,reason: null == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String,ts: freezed == ts ? _self.ts : ts // ignore: cast_nullable_to_non_nullable
as DateTime?,rule: null == rule ? _self.rule : rule // ignore: cast_nullable_to_non_nullable
as String,file: null == file ? _self.file : file // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class LessonDroppedRow extends LedgerRow {
  const LessonDroppedRow({required this.reason, required  Map<String, Object?> entry, this.ts}): _entry = entry,super._();
  

 final  String reason;
 final  Map<String, Object?> _entry;
 Map<String, Object?> get entry {
  if (_entry is EqualUnmodifiableMapView) return _entry;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_entry);
}

@override final  DateTime? ts;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LessonDroppedRowCopyWith<LessonDroppedRow> get copyWith => _$LessonDroppedRowCopyWithImpl<LessonDroppedRow>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is LessonDroppedRow&&(identical(other.reason, reason) || other.reason == reason)&&const DeepCollectionEquality().equals(other.entry, _entry)&&(identical(other.ts, ts) || other.ts == ts));
}


@override
int get hashCode {
    return Object.hash(runtimeType,reason,const DeepCollectionEquality().hash(_entry),ts);
}

@override
String toString() {
    return 'LedgerRow.lessonDropped(reason: $reason, entry: $entry, ts: $ts)';
}


}

/// @nodoc
abstract mixin class $LessonDroppedRowCopyWith<$Res> implements $LedgerRowCopyWith<$Res> {
  factory $LessonDroppedRowCopyWith(LessonDroppedRow value, $Res Function(LessonDroppedRow) _then) = _$LessonDroppedRowCopyWithImpl;
@override @useResult
$Res call({
 String reason, Map<String, Object?> entry, DateTime? ts
});




}
/// @nodoc
class _$LessonDroppedRowCopyWithImpl<$Res>
    implements $LessonDroppedRowCopyWith<$Res> {
  _$LessonDroppedRowCopyWithImpl(this._self, this._then);

  final LessonDroppedRow _self;
  final $Res Function(LessonDroppedRow) _then;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? reason = null,Object? entry = null,Object? ts = freezed,}) {
  return _then(LessonDroppedRow(
reason: null == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String,entry: null == entry ? _self._entry : entry // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>,ts: freezed == ts ? _self.ts : ts // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

/// @nodoc


class RetryRow extends LedgerRow {
  const RetryRow({required this.what, required this.attempts, required this.seconds, this.ts}): super._();
  

 final  String what;
 final  int attempts;
 final  int seconds;
@override final  DateTime? ts;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RetryRowCopyWith<RetryRow> get copyWith => _$RetryRowCopyWithImpl<RetryRow>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is RetryRow&&(identical(other.what, what) || other.what == what)&&(identical(other.attempts, attempts) || other.attempts == attempts)&&(identical(other.seconds, seconds) || other.seconds == seconds)&&(identical(other.ts, ts) || other.ts == ts));
}


@override
int get hashCode {
    return Object.hash(runtimeType,what,attempts,seconds,ts);
}

@override
String toString() {
    return 'LedgerRow.retry(what: $what, attempts: $attempts, seconds: $seconds, ts: $ts)';
}


}

/// @nodoc
abstract mixin class $RetryRowCopyWith<$Res> implements $LedgerRowCopyWith<$Res> {
  factory $RetryRowCopyWith(RetryRow value, $Res Function(RetryRow) _then) = _$RetryRowCopyWithImpl;
@override @useResult
$Res call({
 String what, int attempts, int seconds, DateTime? ts
});




}
/// @nodoc
class _$RetryRowCopyWithImpl<$Res>
    implements $RetryRowCopyWith<$Res> {
  _$RetryRowCopyWithImpl(this._self, this._then);

  final RetryRow _self;
  final $Res Function(RetryRow) _then;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? what = null,Object? attempts = null,Object? seconds = null,Object? ts = freezed,}) {
  return _then(RetryRow(
what: null == what ? _self.what : what // ignore: cast_nullable_to_non_nullable
as String,attempts: null == attempts ? _self.attempts : attempts // ignore: cast_nullable_to_non_nullable
as int,seconds: null == seconds ? _self.seconds : seconds // ignore: cast_nullable_to_non_nullable
as int,ts: freezed == ts ? _self.ts : ts // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

/// @nodoc


class RevertedRow extends LedgerRow {
  const RevertedRow({required  List<String> paths, this.ts}): _paths = paths,super._();
  

 final  List<String> _paths;
 List<String> get paths {
  if (_paths is EqualUnmodifiableListView) return _paths;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_paths);
}

@override final  DateTime? ts;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RevertedRowCopyWith<RevertedRow> get copyWith => _$RevertedRowCopyWithImpl<RevertedRow>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is RevertedRow&&const DeepCollectionEquality().equals(other.paths, _paths)&&(identical(other.ts, ts) || other.ts == ts));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_paths),ts);
}

@override
String toString() {
    return 'LedgerRow.reverted(paths: $paths, ts: $ts)';
}


}

/// @nodoc
abstract mixin class $RevertedRowCopyWith<$Res> implements $LedgerRowCopyWith<$Res> {
  factory $RevertedRowCopyWith(RevertedRow value, $Res Function(RevertedRow) _then) = _$RevertedRowCopyWithImpl;
@override @useResult
$Res call({
 List<String> paths, DateTime? ts
});




}
/// @nodoc
class _$RevertedRowCopyWithImpl<$Res>
    implements $RevertedRowCopyWith<$Res> {
  _$RevertedRowCopyWithImpl(this._self, this._then);

  final RevertedRow _self;
  final $Res Function(RevertedRow) _then;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? paths = null,Object? ts = freezed,}) {
  return _then(RevertedRow(
paths: null == paths ? _self._paths : paths // ignore: cast_nullable_to_non_nullable
as List<String>,ts: freezed == ts ? _self.ts : ts // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

/// @nodoc


class RedactedRow extends LedgerRow {
  const RedactedRow({required this.where, required  List<String> names, this.ts}): _names = names,super._();
  

 final  String where;
 final  List<String> _names;
 List<String> get names {
  if (_names is EqualUnmodifiableListView) return _names;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_names);
}

@override final  DateTime? ts;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RedactedRowCopyWith<RedactedRow> get copyWith => _$RedactedRowCopyWithImpl<RedactedRow>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is RedactedRow&&(identical(other.where, where) || other.where == where)&&const DeepCollectionEquality().equals(other.names, _names)&&(identical(other.ts, ts) || other.ts == ts));
}


@override
int get hashCode {
    return Object.hash(runtimeType,where,const DeepCollectionEquality().hash(_names),ts);
}

@override
String toString() {
    return 'LedgerRow.redacted(where: $where, names: $names, ts: $ts)';
}


}

/// @nodoc
abstract mixin class $RedactedRowCopyWith<$Res> implements $LedgerRowCopyWith<$Res> {
  factory $RedactedRowCopyWith(RedactedRow value, $Res Function(RedactedRow) _then) = _$RedactedRowCopyWithImpl;
@override @useResult
$Res call({
 String where, List<String> names, DateTime? ts
});




}
/// @nodoc
class _$RedactedRowCopyWithImpl<$Res>
    implements $RedactedRowCopyWith<$Res> {
  _$RedactedRowCopyWithImpl(this._self, this._then);

  final RedactedRow _self;
  final $Res Function(RedactedRow) _then;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? where = null,Object? names = null,Object? ts = freezed,}) {
  return _then(RedactedRow(
where: null == where ? _self.where : where // ignore: cast_nullable_to_non_nullable
as String,names: null == names ? _self._names : names // ignore: cast_nullable_to_non_nullable
as List<String>,ts: freezed == ts ? _self.ts : ts // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

/// @nodoc


class AmendmentRow extends LedgerRow {
  const AmendmentRow({required this.step, required this.sha, required this.summary, this.ts}): super._();
  

 final  String step;
 final  String sha;
 final  String summary;
@override final  DateTime? ts;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AmendmentRowCopyWith<AmendmentRow> get copyWith => _$AmendmentRowCopyWithImpl<AmendmentRow>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is AmendmentRow&&(identical(other.step, step) || other.step == step)&&(identical(other.sha, sha) || other.sha == sha)&&(identical(other.summary, summary) || other.summary == summary)&&(identical(other.ts, ts) || other.ts == ts));
}


@override
int get hashCode {
    return Object.hash(runtimeType,step,sha,summary,ts);
}

@override
String toString() {
    return 'LedgerRow.amendment(step: $step, sha: $sha, summary: $summary, ts: $ts)';
}


}

/// @nodoc
abstract mixin class $AmendmentRowCopyWith<$Res> implements $LedgerRowCopyWith<$Res> {
  factory $AmendmentRowCopyWith(AmendmentRow value, $Res Function(AmendmentRow) _then) = _$AmendmentRowCopyWithImpl;
@override @useResult
$Res call({
 String step, String sha, String summary, DateTime? ts
});




}
/// @nodoc
class _$AmendmentRowCopyWithImpl<$Res>
    implements $AmendmentRowCopyWith<$Res> {
  _$AmendmentRowCopyWithImpl(this._self, this._then);

  final AmendmentRow _self;
  final $Res Function(AmendmentRow) _then;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? step = null,Object? sha = null,Object? summary = null,Object? ts = freezed,}) {
  return _then(AmendmentRow(
step: null == step ? _self.step : step // ignore: cast_nullable_to_non_nullable
as String,sha: null == sha ? _self.sha : sha // ignore: cast_nullable_to_non_nullable
as String,summary: null == summary ? _self.summary : summary // ignore: cast_nullable_to_non_nullable
as String,ts: freezed == ts ? _self.ts : ts // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

/// @nodoc


class WarningRow extends LedgerRow {
  const WarningRow({required this.where, required this.message, this.ts}): super._();
  

 final  String where;
 final  String message;
@override final  DateTime? ts;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$WarningRowCopyWith<WarningRow> get copyWith => _$WarningRowCopyWithImpl<WarningRow>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is WarningRow&&(identical(other.where, where) || other.where == where)&&(identical(other.message, message) || other.message == message)&&(identical(other.ts, ts) || other.ts == ts));
}


@override
int get hashCode {
    return Object.hash(runtimeType,where,message,ts);
}

@override
String toString() {
    return 'LedgerRow.warning(where: $where, message: $message, ts: $ts)';
}


}

/// @nodoc
abstract mixin class $WarningRowCopyWith<$Res> implements $LedgerRowCopyWith<$Res> {
  factory $WarningRowCopyWith(WarningRow value, $Res Function(WarningRow) _then) = _$WarningRowCopyWithImpl;
@override @useResult
$Res call({
 String where, String message, DateTime? ts
});




}
/// @nodoc
class _$WarningRowCopyWithImpl<$Res>
    implements $WarningRowCopyWith<$Res> {
  _$WarningRowCopyWithImpl(this._self, this._then);

  final WarningRow _self;
  final $Res Function(WarningRow) _then;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? where = null,Object? message = null,Object? ts = freezed,}) {
  return _then(WarningRow(
where: null == where ? _self.where : where // ignore: cast_nullable_to_non_nullable
as String,message: null == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String,ts: freezed == ts ? _self.ts : ts // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

/// @nodoc


class UnknownRow extends LedgerRow {
  const UnknownRow({required  Map<String, Object?> raw, this.ts}): _raw = raw,super._();
  

 final  Map<String, Object?> _raw;
 Map<String, Object?> get raw {
  if (_raw is EqualUnmodifiableMapView) return _raw;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_raw);
}

@override final  DateTime? ts;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$UnknownRowCopyWith<UnknownRow> get copyWith => _$UnknownRowCopyWithImpl<UnknownRow>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is UnknownRow&&const DeepCollectionEquality().equals(other.raw, _raw)&&(identical(other.ts, ts) || other.ts == ts));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_raw),ts);
}

@override
String toString() {
    return 'LedgerRow.unknown(raw: $raw, ts: $ts)';
}


}

/// @nodoc
abstract mixin class $UnknownRowCopyWith<$Res> implements $LedgerRowCopyWith<$Res> {
  factory $UnknownRowCopyWith(UnknownRow value, $Res Function(UnknownRow) _then) = _$UnknownRowCopyWithImpl;
@override @useResult
$Res call({
 Map<String, Object?> raw, DateTime? ts
});




}
/// @nodoc
class _$UnknownRowCopyWithImpl<$Res>
    implements $UnknownRowCopyWith<$Res> {
  _$UnknownRowCopyWithImpl(this._self, this._then);

  final UnknownRow _self;
  final $Res Function(UnknownRow) _then;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? raw = null,Object? ts = freezed,}) {
  return _then(UnknownRow(
raw: null == raw ? _self._raw : raw // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>,ts: freezed == ts ? _self.ts : ts // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

// dart format on
