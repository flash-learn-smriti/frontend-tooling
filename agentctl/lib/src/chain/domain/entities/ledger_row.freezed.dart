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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( RunStartRow value)?  runStart,TResult Function( RunEndRow value)?  runEnd,TResult Function( InterruptedRow value)?  interrupted,TResult Function( LaunchRow value)?  launch,TResult Function( WatchdogRow value)?  watchdog,TResult Function( GateWatchdogRow value)?  gateWatchdog,TResult Function( SleepRow value)?  sleep,TResult Function( OverrideRow value)?  override,TResult Function( PassRow value)?  pass,TResult Function( NoProgressRow value)?  noProgress,TResult Function( AgentRow value)?  agent,TResult Function( GateRow value)?  gate,TResult Function( HaltRow value)?  halt,TResult Function( RulingRow value)?  ruling,TResult Function( VerdictRow value)?  verdict,TResult Function( DeferredRow value)?  deferred,TResult Function( LessonDroppedRow value)?  lessonDropped,TResult Function( RetryRow value)?  retry,TResult Function( RevertedRow value)?  reverted,TResult Function( RedactedRow value)?  redacted,TResult Function( UnknownRow value)?  unknown,required TResult orElse(),}){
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
return gate(_that);case HaltRow() when halt != null:
return halt(_that);case RulingRow() when ruling != null:
return ruling(_that);case VerdictRow() when verdict != null:
return verdict(_that);case DeferredRow() when deferred != null:
return deferred(_that);case LessonDroppedRow() when lessonDropped != null:
return lessonDropped(_that);case RetryRow() when retry != null:
return retry(_that);case RevertedRow() when reverted != null:
return reverted(_that);case RedactedRow() when redacted != null:
return redacted(_that);case UnknownRow() when unknown != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( RunStartRow value)  runStart,required TResult Function( RunEndRow value)  runEnd,required TResult Function( InterruptedRow value)  interrupted,required TResult Function( LaunchRow value)  launch,required TResult Function( WatchdogRow value)  watchdog,required TResult Function( GateWatchdogRow value)  gateWatchdog,required TResult Function( SleepRow value)  sleep,required TResult Function( OverrideRow value)  override,required TResult Function( PassRow value)  pass,required TResult Function( NoProgressRow value)  noProgress,required TResult Function( AgentRow value)  agent,required TResult Function( GateRow value)  gate,required TResult Function( HaltRow value)  halt,required TResult Function( RulingRow value)  ruling,required TResult Function( VerdictRow value)  verdict,required TResult Function( DeferredRow value)  deferred,required TResult Function( LessonDroppedRow value)  lessonDropped,required TResult Function( RetryRow value)  retry,required TResult Function( RevertedRow value)  reverted,required TResult Function( RedactedRow value)  redacted,required TResult Function( UnknownRow value)  unknown,}){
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
return gate(_that);case HaltRow():
return halt(_that);case RulingRow():
return ruling(_that);case VerdictRow():
return verdict(_that);case DeferredRow():
return deferred(_that);case LessonDroppedRow():
return lessonDropped(_that);case RetryRow():
return retry(_that);case RevertedRow():
return reverted(_that);case RedactedRow():
return redacted(_that);case UnknownRow():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( RunStartRow value)?  runStart,TResult? Function( RunEndRow value)?  runEnd,TResult? Function( InterruptedRow value)?  interrupted,TResult? Function( LaunchRow value)?  launch,TResult? Function( WatchdogRow value)?  watchdog,TResult? Function( GateWatchdogRow value)?  gateWatchdog,TResult? Function( SleepRow value)?  sleep,TResult? Function( OverrideRow value)?  override,TResult? Function( PassRow value)?  pass,TResult? Function( NoProgressRow value)?  noProgress,TResult? Function( AgentRow value)?  agent,TResult? Function( GateRow value)?  gate,TResult? Function( HaltRow value)?  halt,TResult? Function( RulingRow value)?  ruling,TResult? Function( VerdictRow value)?  verdict,TResult? Function( DeferredRow value)?  deferred,TResult? Function( LessonDroppedRow value)?  lessonDropped,TResult? Function( RetryRow value)?  retry,TResult? Function( RevertedRow value)?  reverted,TResult? Function( RedactedRow value)?  redacted,TResult? Function( UnknownRow value)?  unknown,}){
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
return gate(_that);case HaltRow() when halt != null:
return halt(_that);case RulingRow() when ruling != null:
return ruling(_that);case VerdictRow() when verdict != null:
return verdict(_that);case DeferredRow() when deferred != null:
return deferred(_that);case LessonDroppedRow() when lessonDropped != null:
return lessonDropped(_that);case RetryRow() when retry != null:
return retry(_that);case RevertedRow() when reverted != null:
return reverted(_that);case RedactedRow() when redacted != null:
return redacted(_that);case UnknownRow() when unknown != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( DateTime? ts)?  runStart,TResult Function( DateTime? ts,  int? exit)?  runEnd,TResult Function( DateTime? ts,  String key)?  interrupted,TResult Function( DateTime? ts,  String key,  String role,  int rung,  int attempt,  String model,  String effort,  String session,  String launch)?  launch,TResult Function( DateTime? ts,  String key,  String role,  String limit,  String session)?  watchdog,TResult Function( DateTime? ts,  String key,  String gate,  int seconds)?  gateWatchdog,TResult Function( DateTime? ts,  String key,  int seconds)?  sleep,TResult Function( DateTime? ts,  String key,  String reason)?  override,TResult Function( DateTime? ts,  String key,  int rung,  String? lastFailure)?  pass,TResult Function( DateTime? ts,  String key,  int rung,  String fingerprint,  String action)?  noProgress,TResult Function( DateTime? ts,  String launch,  String key,  String role,  int rung,  int attempt,  String model,  String effort,  String session,  String subtype,  String? status,  int turns,  int durationMs,  Usage usage,  double costUsd,  int calls,  int firstContext,  int peakContext,  Map<String, int> tools,  List<String> denials,  bool reconciled)?  agent,TResult Function( DateTime? ts,  String gate,  String key,  bool ok,  int exit,  String summary,  int seconds,  int? packagesRun,  int? packagesCached)?  gate,TResult Function( DateTime? ts,  String where,  String reason,  String step,  bool infra)?  halt,TResult Function( DateTime? ts,  String step,  String verdict)?  ruling,TResult Function( DateTime? ts,  String stage,  String id,  bool refuted,  String source)?  verdict,TResult Function( DateTime? ts,  String stage,  String id,  String reason)?  deferred,TResult Function( DateTime? ts,  String reason,  Map<String, Object?> entry)?  lessonDropped,TResult Function( DateTime? ts,  String what,  int attempts,  int seconds)?  retry,TResult Function( DateTime? ts,  List<String> paths)?  reverted,TResult Function( DateTime? ts,  String where,  List<String> names)?  redacted,TResult Function( DateTime? ts,  Map<String, Object?> raw)?  unknown,required TResult orElse(),}) {final _that = this;
switch (_that) {
case RunStartRow() when runStart != null:
return runStart(_that.ts);case RunEndRow() when runEnd != null:
return runEnd(_that.ts,_that.exit);case InterruptedRow() when interrupted != null:
return interrupted(_that.ts,_that.key);case LaunchRow() when launch != null:
return launch(_that.ts,_that.key,_that.role,_that.rung,_that.attempt,_that.model,_that.effort,_that.session,_that.launch);case WatchdogRow() when watchdog != null:
return watchdog(_that.ts,_that.key,_that.role,_that.limit,_that.session);case GateWatchdogRow() when gateWatchdog != null:
return gateWatchdog(_that.ts,_that.key,_that.gate,_that.seconds);case SleepRow() when sleep != null:
return sleep(_that.ts,_that.key,_that.seconds);case OverrideRow() when override != null:
return override(_that.ts,_that.key,_that.reason);case PassRow() when pass != null:
return pass(_that.ts,_that.key,_that.rung,_that.lastFailure);case NoProgressRow() when noProgress != null:
return noProgress(_that.ts,_that.key,_that.rung,_that.fingerprint,_that.action);case AgentRow() when agent != null:
return agent(_that.ts,_that.launch,_that.key,_that.role,_that.rung,_that.attempt,_that.model,_that.effort,_that.session,_that.subtype,_that.status,_that.turns,_that.durationMs,_that.usage,_that.costUsd,_that.calls,_that.firstContext,_that.peakContext,_that.tools,_that.denials,_that.reconciled);case GateRow() when gate != null:
return gate(_that.ts,_that.gate,_that.key,_that.ok,_that.exit,_that.summary,_that.seconds,_that.packagesRun,_that.packagesCached);case HaltRow() when halt != null:
return halt(_that.ts,_that.where,_that.reason,_that.step,_that.infra);case RulingRow() when ruling != null:
return ruling(_that.ts,_that.step,_that.verdict);case VerdictRow() when verdict != null:
return verdict(_that.ts,_that.stage,_that.id,_that.refuted,_that.source);case DeferredRow() when deferred != null:
return deferred(_that.ts,_that.stage,_that.id,_that.reason);case LessonDroppedRow() when lessonDropped != null:
return lessonDropped(_that.ts,_that.reason,_that.entry);case RetryRow() when retry != null:
return retry(_that.ts,_that.what,_that.attempts,_that.seconds);case RevertedRow() when reverted != null:
return reverted(_that.ts,_that.paths);case RedactedRow() when redacted != null:
return redacted(_that.ts,_that.where,_that.names);case UnknownRow() when unknown != null:
return unknown(_that.ts,_that.raw);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( DateTime? ts)  runStart,required TResult Function( DateTime? ts,  int? exit)  runEnd,required TResult Function( DateTime? ts,  String key)  interrupted,required TResult Function( DateTime? ts,  String key,  String role,  int rung,  int attempt,  String model,  String effort,  String session,  String launch)  launch,required TResult Function( DateTime? ts,  String key,  String role,  String limit,  String session)  watchdog,required TResult Function( DateTime? ts,  String key,  String gate,  int seconds)  gateWatchdog,required TResult Function( DateTime? ts,  String key,  int seconds)  sleep,required TResult Function( DateTime? ts,  String key,  String reason)  override,required TResult Function( DateTime? ts,  String key,  int rung,  String? lastFailure)  pass,required TResult Function( DateTime? ts,  String key,  int rung,  String fingerprint,  String action)  noProgress,required TResult Function( DateTime? ts,  String launch,  String key,  String role,  int rung,  int attempt,  String model,  String effort,  String session,  String subtype,  String? status,  int turns,  int durationMs,  Usage usage,  double costUsd,  int calls,  int firstContext,  int peakContext,  Map<String, int> tools,  List<String> denials,  bool reconciled)  agent,required TResult Function( DateTime? ts,  String gate,  String key,  bool ok,  int exit,  String summary,  int seconds,  int? packagesRun,  int? packagesCached)  gate,required TResult Function( DateTime? ts,  String where,  String reason,  String step,  bool infra)  halt,required TResult Function( DateTime? ts,  String step,  String verdict)  ruling,required TResult Function( DateTime? ts,  String stage,  String id,  bool refuted,  String source)  verdict,required TResult Function( DateTime? ts,  String stage,  String id,  String reason)  deferred,required TResult Function( DateTime? ts,  String reason,  Map<String, Object?> entry)  lessonDropped,required TResult Function( DateTime? ts,  String what,  int attempts,  int seconds)  retry,required TResult Function( DateTime? ts,  List<String> paths)  reverted,required TResult Function( DateTime? ts,  String where,  List<String> names)  redacted,required TResult Function( DateTime? ts,  Map<String, Object?> raw)  unknown,}) {final _that = this;
switch (_that) {
case RunStartRow():
return runStart(_that.ts);case RunEndRow():
return runEnd(_that.ts,_that.exit);case InterruptedRow():
return interrupted(_that.ts,_that.key);case LaunchRow():
return launch(_that.ts,_that.key,_that.role,_that.rung,_that.attempt,_that.model,_that.effort,_that.session,_that.launch);case WatchdogRow():
return watchdog(_that.ts,_that.key,_that.role,_that.limit,_that.session);case GateWatchdogRow():
return gateWatchdog(_that.ts,_that.key,_that.gate,_that.seconds);case SleepRow():
return sleep(_that.ts,_that.key,_that.seconds);case OverrideRow():
return override(_that.ts,_that.key,_that.reason);case PassRow():
return pass(_that.ts,_that.key,_that.rung,_that.lastFailure);case NoProgressRow():
return noProgress(_that.ts,_that.key,_that.rung,_that.fingerprint,_that.action);case AgentRow():
return agent(_that.ts,_that.launch,_that.key,_that.role,_that.rung,_that.attempt,_that.model,_that.effort,_that.session,_that.subtype,_that.status,_that.turns,_that.durationMs,_that.usage,_that.costUsd,_that.calls,_that.firstContext,_that.peakContext,_that.tools,_that.denials,_that.reconciled);case GateRow():
return gate(_that.ts,_that.gate,_that.key,_that.ok,_that.exit,_that.summary,_that.seconds,_that.packagesRun,_that.packagesCached);case HaltRow():
return halt(_that.ts,_that.where,_that.reason,_that.step,_that.infra);case RulingRow():
return ruling(_that.ts,_that.step,_that.verdict);case VerdictRow():
return verdict(_that.ts,_that.stage,_that.id,_that.refuted,_that.source);case DeferredRow():
return deferred(_that.ts,_that.stage,_that.id,_that.reason);case LessonDroppedRow():
return lessonDropped(_that.ts,_that.reason,_that.entry);case RetryRow():
return retry(_that.ts,_that.what,_that.attempts,_that.seconds);case RevertedRow():
return reverted(_that.ts,_that.paths);case RedactedRow():
return redacted(_that.ts,_that.where,_that.names);case UnknownRow():
return unknown(_that.ts,_that.raw);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( DateTime? ts)?  runStart,TResult? Function( DateTime? ts,  int? exit)?  runEnd,TResult? Function( DateTime? ts,  String key)?  interrupted,TResult? Function( DateTime? ts,  String key,  String role,  int rung,  int attempt,  String model,  String effort,  String session,  String launch)?  launch,TResult? Function( DateTime? ts,  String key,  String role,  String limit,  String session)?  watchdog,TResult? Function( DateTime? ts,  String key,  String gate,  int seconds)?  gateWatchdog,TResult? Function( DateTime? ts,  String key,  int seconds)?  sleep,TResult? Function( DateTime? ts,  String key,  String reason)?  override,TResult? Function( DateTime? ts,  String key,  int rung,  String? lastFailure)?  pass,TResult? Function( DateTime? ts,  String key,  int rung,  String fingerprint,  String action)?  noProgress,TResult? Function( DateTime? ts,  String launch,  String key,  String role,  int rung,  int attempt,  String model,  String effort,  String session,  String subtype,  String? status,  int turns,  int durationMs,  Usage usage,  double costUsd,  int calls,  int firstContext,  int peakContext,  Map<String, int> tools,  List<String> denials,  bool reconciled)?  agent,TResult? Function( DateTime? ts,  String gate,  String key,  bool ok,  int exit,  String summary,  int seconds,  int? packagesRun,  int? packagesCached)?  gate,TResult? Function( DateTime? ts,  String where,  String reason,  String step,  bool infra)?  halt,TResult? Function( DateTime? ts,  String step,  String verdict)?  ruling,TResult? Function( DateTime? ts,  String stage,  String id,  bool refuted,  String source)?  verdict,TResult? Function( DateTime? ts,  String stage,  String id,  String reason)?  deferred,TResult? Function( DateTime? ts,  String reason,  Map<String, Object?> entry)?  lessonDropped,TResult? Function( DateTime? ts,  String what,  int attempts,  int seconds)?  retry,TResult? Function( DateTime? ts,  List<String> paths)?  reverted,TResult? Function( DateTime? ts,  String where,  List<String> names)?  redacted,TResult? Function( DateTime? ts,  Map<String, Object?> raw)?  unknown,}) {final _that = this;
switch (_that) {
case RunStartRow() when runStart != null:
return runStart(_that.ts);case RunEndRow() when runEnd != null:
return runEnd(_that.ts,_that.exit);case InterruptedRow() when interrupted != null:
return interrupted(_that.ts,_that.key);case LaunchRow() when launch != null:
return launch(_that.ts,_that.key,_that.role,_that.rung,_that.attempt,_that.model,_that.effort,_that.session,_that.launch);case WatchdogRow() when watchdog != null:
return watchdog(_that.ts,_that.key,_that.role,_that.limit,_that.session);case GateWatchdogRow() when gateWatchdog != null:
return gateWatchdog(_that.ts,_that.key,_that.gate,_that.seconds);case SleepRow() when sleep != null:
return sleep(_that.ts,_that.key,_that.seconds);case OverrideRow() when override != null:
return override(_that.ts,_that.key,_that.reason);case PassRow() when pass != null:
return pass(_that.ts,_that.key,_that.rung,_that.lastFailure);case NoProgressRow() when noProgress != null:
return noProgress(_that.ts,_that.key,_that.rung,_that.fingerprint,_that.action);case AgentRow() when agent != null:
return agent(_that.ts,_that.launch,_that.key,_that.role,_that.rung,_that.attempt,_that.model,_that.effort,_that.session,_that.subtype,_that.status,_that.turns,_that.durationMs,_that.usage,_that.costUsd,_that.calls,_that.firstContext,_that.peakContext,_that.tools,_that.denials,_that.reconciled);case GateRow() when gate != null:
return gate(_that.ts,_that.gate,_that.key,_that.ok,_that.exit,_that.summary,_that.seconds,_that.packagesRun,_that.packagesCached);case HaltRow() when halt != null:
return halt(_that.ts,_that.where,_that.reason,_that.step,_that.infra);case RulingRow() when ruling != null:
return ruling(_that.ts,_that.step,_that.verdict);case VerdictRow() when verdict != null:
return verdict(_that.ts,_that.stage,_that.id,_that.refuted,_that.source);case DeferredRow() when deferred != null:
return deferred(_that.ts,_that.stage,_that.id,_that.reason);case LessonDroppedRow() when lessonDropped != null:
return lessonDropped(_that.ts,_that.reason,_that.entry);case RetryRow() when retry != null:
return retry(_that.ts,_that.what,_that.attempts,_that.seconds);case RevertedRow() when reverted != null:
return reverted(_that.ts,_that.paths);case RedactedRow() when redacted != null:
return redacted(_that.ts,_that.where,_that.names);case UnknownRow() when unknown != null:
return unknown(_that.ts,_that.raw);case _:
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
  const InterruptedRow({this.ts, required this.key}): super._();
  

@override final  DateTime? ts;
 final  String key;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$InterruptedRowCopyWith<InterruptedRow> get copyWith => _$InterruptedRowCopyWithImpl<InterruptedRow>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is InterruptedRow&&(identical(other.ts, ts) || other.ts == ts)&&(identical(other.key, key) || other.key == key));
}


@override
int get hashCode {
    return Object.hash(runtimeType,ts,key);
}

@override
String toString() {
    return 'LedgerRow.interrupted(ts: $ts, key: $key)';
}


}

/// @nodoc
abstract mixin class $InterruptedRowCopyWith<$Res> implements $LedgerRowCopyWith<$Res> {
  factory $InterruptedRowCopyWith(InterruptedRow value, $Res Function(InterruptedRow) _then) = _$InterruptedRowCopyWithImpl;
@override @useResult
$Res call({
 DateTime? ts, String key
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
@override @pragma('vm:prefer-inline') $Res call({Object? ts = freezed,Object? key = null,}) {
  return _then(InterruptedRow(
ts: freezed == ts ? _self.ts : ts // ignore: cast_nullable_to_non_nullable
as DateTime?,key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class LaunchRow extends LedgerRow {
  const LaunchRow({this.ts, required this.key, required this.role, required this.rung, required this.attempt, required this.model, required this.effort, required this.session, required this.launch}): super._();
  

@override final  DateTime? ts;
 final  String key;
 final  String role;
 final  int rung;
 final  int attempt;
 final  String model;
 final  String effort;
 final  String session;
 final  String launch;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LaunchRowCopyWith<LaunchRow> get copyWith => _$LaunchRowCopyWithImpl<LaunchRow>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is LaunchRow&&(identical(other.ts, ts) || other.ts == ts)&&(identical(other.key, key) || other.key == key)&&(identical(other.role, role) || other.role == role)&&(identical(other.rung, rung) || other.rung == rung)&&(identical(other.attempt, attempt) || other.attempt == attempt)&&(identical(other.model, model) || other.model == model)&&(identical(other.effort, effort) || other.effort == effort)&&(identical(other.session, session) || other.session == session)&&(identical(other.launch, launch) || other.launch == launch));
}


@override
int get hashCode {
    return Object.hash(runtimeType,ts,key,role,rung,attempt,model,effort,session,launch);
}

@override
String toString() {
    return 'LedgerRow.launch(ts: $ts, key: $key, role: $role, rung: $rung, attempt: $attempt, model: $model, effort: $effort, session: $session, launch: $launch)';
}


}

/// @nodoc
abstract mixin class $LaunchRowCopyWith<$Res> implements $LedgerRowCopyWith<$Res> {
  factory $LaunchRowCopyWith(LaunchRow value, $Res Function(LaunchRow) _then) = _$LaunchRowCopyWithImpl;
@override @useResult
$Res call({
 DateTime? ts, String key, String role, int rung, int attempt, String model, String effort, String session, String launch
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
@override @pragma('vm:prefer-inline') $Res call({Object? ts = freezed,Object? key = null,Object? role = null,Object? rung = null,Object? attempt = null,Object? model = null,Object? effort = null,Object? session = null,Object? launch = null,}) {
  return _then(LaunchRow(
ts: freezed == ts ? _self.ts : ts // ignore: cast_nullable_to_non_nullable
as DateTime?,key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,role: null == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as String,rung: null == rung ? _self.rung : rung // ignore: cast_nullable_to_non_nullable
as int,attempt: null == attempt ? _self.attempt : attempt // ignore: cast_nullable_to_non_nullable
as int,model: null == model ? _self.model : model // ignore: cast_nullable_to_non_nullable
as String,effort: null == effort ? _self.effort : effort // ignore: cast_nullable_to_non_nullable
as String,session: null == session ? _self.session : session // ignore: cast_nullable_to_non_nullable
as String,launch: null == launch ? _self.launch : launch // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class WatchdogRow extends LedgerRow {
  const WatchdogRow({this.ts, required this.key, required this.role, required this.limit, required this.session}): super._();
  

@override final  DateTime? ts;
 final  String key;
 final  String role;
 final  String limit;
 final  String session;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$WatchdogRowCopyWith<WatchdogRow> get copyWith => _$WatchdogRowCopyWithImpl<WatchdogRow>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is WatchdogRow&&(identical(other.ts, ts) || other.ts == ts)&&(identical(other.key, key) || other.key == key)&&(identical(other.role, role) || other.role == role)&&(identical(other.limit, limit) || other.limit == limit)&&(identical(other.session, session) || other.session == session));
}


@override
int get hashCode {
    return Object.hash(runtimeType,ts,key,role,limit,session);
}

@override
String toString() {
    return 'LedgerRow.watchdog(ts: $ts, key: $key, role: $role, limit: $limit, session: $session)';
}


}

/// @nodoc
abstract mixin class $WatchdogRowCopyWith<$Res> implements $LedgerRowCopyWith<$Res> {
  factory $WatchdogRowCopyWith(WatchdogRow value, $Res Function(WatchdogRow) _then) = _$WatchdogRowCopyWithImpl;
@override @useResult
$Res call({
 DateTime? ts, String key, String role, String limit, String session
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
@override @pragma('vm:prefer-inline') $Res call({Object? ts = freezed,Object? key = null,Object? role = null,Object? limit = null,Object? session = null,}) {
  return _then(WatchdogRow(
ts: freezed == ts ? _self.ts : ts // ignore: cast_nullable_to_non_nullable
as DateTime?,key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,role: null == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as String,limit: null == limit ? _self.limit : limit // ignore: cast_nullable_to_non_nullable
as String,session: null == session ? _self.session : session // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class GateWatchdogRow extends LedgerRow {
  const GateWatchdogRow({this.ts, required this.key, required this.gate, required this.seconds}): super._();
  

@override final  DateTime? ts;
 final  String key;
 final  String gate;
 final  int seconds;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$GateWatchdogRowCopyWith<GateWatchdogRow> get copyWith => _$GateWatchdogRowCopyWithImpl<GateWatchdogRow>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is GateWatchdogRow&&(identical(other.ts, ts) || other.ts == ts)&&(identical(other.key, key) || other.key == key)&&(identical(other.gate, gate) || other.gate == gate)&&(identical(other.seconds, seconds) || other.seconds == seconds));
}


@override
int get hashCode {
    return Object.hash(runtimeType,ts,key,gate,seconds);
}

@override
String toString() {
    return 'LedgerRow.gateWatchdog(ts: $ts, key: $key, gate: $gate, seconds: $seconds)';
}


}

/// @nodoc
abstract mixin class $GateWatchdogRowCopyWith<$Res> implements $LedgerRowCopyWith<$Res> {
  factory $GateWatchdogRowCopyWith(GateWatchdogRow value, $Res Function(GateWatchdogRow) _then) = _$GateWatchdogRowCopyWithImpl;
@override @useResult
$Res call({
 DateTime? ts, String key, String gate, int seconds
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
@override @pragma('vm:prefer-inline') $Res call({Object? ts = freezed,Object? key = null,Object? gate = null,Object? seconds = null,}) {
  return _then(GateWatchdogRow(
ts: freezed == ts ? _self.ts : ts // ignore: cast_nullable_to_non_nullable
as DateTime?,key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,gate: null == gate ? _self.gate : gate // ignore: cast_nullable_to_non_nullable
as String,seconds: null == seconds ? _self.seconds : seconds // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

/// @nodoc


class SleepRow extends LedgerRow {
  const SleepRow({this.ts, required this.key, required this.seconds}): super._();
  

@override final  DateTime? ts;
 final  String key;
 final  int seconds;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SleepRowCopyWith<SleepRow> get copyWith => _$SleepRowCopyWithImpl<SleepRow>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is SleepRow&&(identical(other.ts, ts) || other.ts == ts)&&(identical(other.key, key) || other.key == key)&&(identical(other.seconds, seconds) || other.seconds == seconds));
}


@override
int get hashCode {
    return Object.hash(runtimeType,ts,key,seconds);
}

@override
String toString() {
    return 'LedgerRow.sleep(ts: $ts, key: $key, seconds: $seconds)';
}


}

/// @nodoc
abstract mixin class $SleepRowCopyWith<$Res> implements $LedgerRowCopyWith<$Res> {
  factory $SleepRowCopyWith(SleepRow value, $Res Function(SleepRow) _then) = _$SleepRowCopyWithImpl;
@override @useResult
$Res call({
 DateTime? ts, String key, int seconds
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
@override @pragma('vm:prefer-inline') $Res call({Object? ts = freezed,Object? key = null,Object? seconds = null,}) {
  return _then(SleepRow(
ts: freezed == ts ? _self.ts : ts // ignore: cast_nullable_to_non_nullable
as DateTime?,key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,seconds: null == seconds ? _self.seconds : seconds // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

/// @nodoc


class OverrideRow extends LedgerRow {
  const OverrideRow({this.ts, required this.key, required this.reason}): super._();
  

@override final  DateTime? ts;
 final  String key;
 final  String reason;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$OverrideRowCopyWith<OverrideRow> get copyWith => _$OverrideRowCopyWithImpl<OverrideRow>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is OverrideRow&&(identical(other.ts, ts) || other.ts == ts)&&(identical(other.key, key) || other.key == key)&&(identical(other.reason, reason) || other.reason == reason));
}


@override
int get hashCode {
    return Object.hash(runtimeType,ts,key,reason);
}

@override
String toString() {
    return 'LedgerRow.override(ts: $ts, key: $key, reason: $reason)';
}


}

/// @nodoc
abstract mixin class $OverrideRowCopyWith<$Res> implements $LedgerRowCopyWith<$Res> {
  factory $OverrideRowCopyWith(OverrideRow value, $Res Function(OverrideRow) _then) = _$OverrideRowCopyWithImpl;
@override @useResult
$Res call({
 DateTime? ts, String key, String reason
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
@override @pragma('vm:prefer-inline') $Res call({Object? ts = freezed,Object? key = null,Object? reason = null,}) {
  return _then(OverrideRow(
ts: freezed == ts ? _self.ts : ts // ignore: cast_nullable_to_non_nullable
as DateTime?,key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,reason: null == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class PassRow extends LedgerRow {
  const PassRow({this.ts, required this.key, required this.rung, this.lastFailure}): super._();
  

@override final  DateTime? ts;
 final  String key;
 final  int rung;
 final  String? lastFailure;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PassRowCopyWith<PassRow> get copyWith => _$PassRowCopyWithImpl<PassRow>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PassRow&&(identical(other.ts, ts) || other.ts == ts)&&(identical(other.key, key) || other.key == key)&&(identical(other.rung, rung) || other.rung == rung)&&(identical(other.lastFailure, lastFailure) || other.lastFailure == lastFailure));
}


@override
int get hashCode {
    return Object.hash(runtimeType,ts,key,rung,lastFailure);
}

@override
String toString() {
    return 'LedgerRow.pass(ts: $ts, key: $key, rung: $rung, lastFailure: $lastFailure)';
}


}

/// @nodoc
abstract mixin class $PassRowCopyWith<$Res> implements $LedgerRowCopyWith<$Res> {
  factory $PassRowCopyWith(PassRow value, $Res Function(PassRow) _then) = _$PassRowCopyWithImpl;
@override @useResult
$Res call({
 DateTime? ts, String key, int rung, String? lastFailure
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
@override @pragma('vm:prefer-inline') $Res call({Object? ts = freezed,Object? key = null,Object? rung = null,Object? lastFailure = freezed,}) {
  return _then(PassRow(
ts: freezed == ts ? _self.ts : ts // ignore: cast_nullable_to_non_nullable
as DateTime?,key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,rung: null == rung ? _self.rung : rung // ignore: cast_nullable_to_non_nullable
as int,lastFailure: freezed == lastFailure ? _self.lastFailure : lastFailure // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

/// @nodoc


class NoProgressRow extends LedgerRow {
  const NoProgressRow({this.ts, required this.key, required this.rung, required this.fingerprint, required this.action}): super._();
  

@override final  DateTime? ts;
 final  String key;
 final  int rung;
 final  String fingerprint;
 final  String action;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$NoProgressRowCopyWith<NoProgressRow> get copyWith => _$NoProgressRowCopyWithImpl<NoProgressRow>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is NoProgressRow&&(identical(other.ts, ts) || other.ts == ts)&&(identical(other.key, key) || other.key == key)&&(identical(other.rung, rung) || other.rung == rung)&&(identical(other.fingerprint, fingerprint) || other.fingerprint == fingerprint)&&(identical(other.action, action) || other.action == action));
}


@override
int get hashCode {
    return Object.hash(runtimeType,ts,key,rung,fingerprint,action);
}

@override
String toString() {
    return 'LedgerRow.noProgress(ts: $ts, key: $key, rung: $rung, fingerprint: $fingerprint, action: $action)';
}


}

/// @nodoc
abstract mixin class $NoProgressRowCopyWith<$Res> implements $LedgerRowCopyWith<$Res> {
  factory $NoProgressRowCopyWith(NoProgressRow value, $Res Function(NoProgressRow) _then) = _$NoProgressRowCopyWithImpl;
@override @useResult
$Res call({
 DateTime? ts, String key, int rung, String fingerprint, String action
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
@override @pragma('vm:prefer-inline') $Res call({Object? ts = freezed,Object? key = null,Object? rung = null,Object? fingerprint = null,Object? action = null,}) {
  return _then(NoProgressRow(
ts: freezed == ts ? _self.ts : ts // ignore: cast_nullable_to_non_nullable
as DateTime?,key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,rung: null == rung ? _self.rung : rung // ignore: cast_nullable_to_non_nullable
as int,fingerprint: null == fingerprint ? _self.fingerprint : fingerprint // ignore: cast_nullable_to_non_nullable
as String,action: null == action ? _self.action : action // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class AgentRow extends LedgerRow {
  const AgentRow({this.ts, required this.launch, required this.key, required this.role, required this.rung, required this.attempt, required this.model, required this.effort, required this.session, required this.subtype, this.status, this.turns = 0, this.durationMs = 0, this.usage = const Usage(), this.costUsd = 0, this.calls = 0, this.firstContext = 0, this.peakContext = 0,  Map<String, int> tools = const <String, int>{},  List<String> denials = const <String>[], this.reconciled = false}): _tools = tools,_denials = denials,super._();
  

@override final  DateTime? ts;
 final  String launch;
 final  String key;
 final  String role;
 final  int rung;
 final  int attempt;
 final  String model;
 final  String effort;
 final  String session;
 final  String subtype;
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
    return identical(this, other) || (other.runtimeType == runtimeType&&other is AgentRow&&(identical(other.ts, ts) || other.ts == ts)&&(identical(other.launch, launch) || other.launch == launch)&&(identical(other.key, key) || other.key == key)&&(identical(other.role, role) || other.role == role)&&(identical(other.rung, rung) || other.rung == rung)&&(identical(other.attempt, attempt) || other.attempt == attempt)&&(identical(other.model, model) || other.model == model)&&(identical(other.effort, effort) || other.effort == effort)&&(identical(other.session, session) || other.session == session)&&(identical(other.subtype, subtype) || other.subtype == subtype)&&(identical(other.status, status) || other.status == status)&&(identical(other.turns, turns) || other.turns == turns)&&(identical(other.durationMs, durationMs) || other.durationMs == durationMs)&&(identical(other.usage, usage) || other.usage == usage)&&(identical(other.costUsd, costUsd) || other.costUsd == costUsd)&&(identical(other.calls, calls) || other.calls == calls)&&(identical(other.firstContext, firstContext) || other.firstContext == firstContext)&&(identical(other.peakContext, peakContext) || other.peakContext == peakContext)&&const DeepCollectionEquality().equals(other.tools, _tools)&&const DeepCollectionEquality().equals(other.denials, _denials)&&(identical(other.reconciled, reconciled) || other.reconciled == reconciled));
}


@override
int get hashCode {
    return Object.hashAll([runtimeType,ts,launch,key,role,rung,attempt,model,effort,session,subtype,status,turns,durationMs,usage,costUsd,calls,firstContext,peakContext,const DeepCollectionEquality().hash(_tools),const DeepCollectionEquality().hash(_denials),reconciled]);
}

@override
String toString() {
    return 'LedgerRow.agent(ts: $ts, launch: $launch, key: $key, role: $role, rung: $rung, attempt: $attempt, model: $model, effort: $effort, session: $session, subtype: $subtype, status: $status, turns: $turns, durationMs: $durationMs, usage: $usage, costUsd: $costUsd, calls: $calls, firstContext: $firstContext, peakContext: $peakContext, tools: $tools, denials: $denials, reconciled: $reconciled)';
}


}

/// @nodoc
abstract mixin class $AgentRowCopyWith<$Res> implements $LedgerRowCopyWith<$Res> {
  factory $AgentRowCopyWith(AgentRow value, $Res Function(AgentRow) _then) = _$AgentRowCopyWithImpl;
@override @useResult
$Res call({
 DateTime? ts, String launch, String key, String role, int rung, int attempt, String model, String effort, String session, String subtype, String? status, int turns, int durationMs, Usage usage, double costUsd, int calls, int firstContext, int peakContext, Map<String, int> tools, List<String> denials, bool reconciled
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
@override @pragma('vm:prefer-inline') $Res call({Object? ts = freezed,Object? launch = null,Object? key = null,Object? role = null,Object? rung = null,Object? attempt = null,Object? model = null,Object? effort = null,Object? session = null,Object? subtype = null,Object? status = freezed,Object? turns = null,Object? durationMs = null,Object? usage = null,Object? costUsd = null,Object? calls = null,Object? firstContext = null,Object? peakContext = null,Object? tools = null,Object? denials = null,Object? reconciled = null,}) {
  return _then(AgentRow(
ts: freezed == ts ? _self.ts : ts // ignore: cast_nullable_to_non_nullable
as DateTime?,launch: null == launch ? _self.launch : launch // ignore: cast_nullable_to_non_nullable
as String,key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,role: null == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as String,rung: null == rung ? _self.rung : rung // ignore: cast_nullable_to_non_nullable
as int,attempt: null == attempt ? _self.attempt : attempt // ignore: cast_nullable_to_non_nullable
as int,model: null == model ? _self.model : model // ignore: cast_nullable_to_non_nullable
as String,effort: null == effort ? _self.effort : effort // ignore: cast_nullable_to_non_nullable
as String,session: null == session ? _self.session : session // ignore: cast_nullable_to_non_nullable
as String,subtype: null == subtype ? _self.subtype : subtype // ignore: cast_nullable_to_non_nullable
as String,status: freezed == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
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
  const GateRow({this.ts, required this.gate, this.key = '', required this.ok, required this.exit, required this.summary, required this.seconds, this.packagesRun, this.packagesCached}): super._();
  

@override final  DateTime? ts;
 final  String gate;
@JsonKey() final  String key;
 final  bool ok;
 final  int exit;
 final  String summary;
 final  int seconds;
 final  int? packagesRun;
 final  int? packagesCached;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$GateRowCopyWith<GateRow> get copyWith => _$GateRowCopyWithImpl<GateRow>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is GateRow&&(identical(other.ts, ts) || other.ts == ts)&&(identical(other.gate, gate) || other.gate == gate)&&(identical(other.key, key) || other.key == key)&&(identical(other.ok, ok) || other.ok == ok)&&(identical(other.exit, exit) || other.exit == exit)&&(identical(other.summary, summary) || other.summary == summary)&&(identical(other.seconds, seconds) || other.seconds == seconds)&&(identical(other.packagesRun, packagesRun) || other.packagesRun == packagesRun)&&(identical(other.packagesCached, packagesCached) || other.packagesCached == packagesCached));
}


@override
int get hashCode {
    return Object.hash(runtimeType,ts,gate,key,ok,exit,summary,seconds,packagesRun,packagesCached);
}

@override
String toString() {
    return 'LedgerRow.gate(ts: $ts, gate: $gate, key: $key, ok: $ok, exit: $exit, summary: $summary, seconds: $seconds, packagesRun: $packagesRun, packagesCached: $packagesCached)';
}


}

/// @nodoc
abstract mixin class $GateRowCopyWith<$Res> implements $LedgerRowCopyWith<$Res> {
  factory $GateRowCopyWith(GateRow value, $Res Function(GateRow) _then) = _$GateRowCopyWithImpl;
@override @useResult
$Res call({
 DateTime? ts, String gate, String key, bool ok, int exit, String summary, int seconds, int? packagesRun, int? packagesCached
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
@override @pragma('vm:prefer-inline') $Res call({Object? ts = freezed,Object? gate = null,Object? key = null,Object? ok = null,Object? exit = null,Object? summary = null,Object? seconds = null,Object? packagesRun = freezed,Object? packagesCached = freezed,}) {
  return _then(GateRow(
ts: freezed == ts ? _self.ts : ts // ignore: cast_nullable_to_non_nullable
as DateTime?,gate: null == gate ? _self.gate : gate // ignore: cast_nullable_to_non_nullable
as String,key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,ok: null == ok ? _self.ok : ok // ignore: cast_nullable_to_non_nullable
as bool,exit: null == exit ? _self.exit : exit // ignore: cast_nullable_to_non_nullable
as int,summary: null == summary ? _self.summary : summary // ignore: cast_nullable_to_non_nullable
as String,seconds: null == seconds ? _self.seconds : seconds // ignore: cast_nullable_to_non_nullable
as int,packagesRun: freezed == packagesRun ? _self.packagesRun : packagesRun // ignore: cast_nullable_to_non_nullable
as int?,packagesCached: freezed == packagesCached ? _self.packagesCached : packagesCached // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}


}

/// @nodoc


class HaltRow extends LedgerRow {
  const HaltRow({this.ts, required this.where, required this.reason, required this.step, this.infra = false}): super._();
  

@override final  DateTime? ts;
 final  String where;
 final  String reason;
 final  String step;
@JsonKey() final  bool infra;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$HaltRowCopyWith<HaltRow> get copyWith => _$HaltRowCopyWithImpl<HaltRow>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is HaltRow&&(identical(other.ts, ts) || other.ts == ts)&&(identical(other.where, where) || other.where == where)&&(identical(other.reason, reason) || other.reason == reason)&&(identical(other.step, step) || other.step == step)&&(identical(other.infra, infra) || other.infra == infra));
}


@override
int get hashCode {
    return Object.hash(runtimeType,ts,where,reason,step,infra);
}

@override
String toString() {
    return 'LedgerRow.halt(ts: $ts, where: $where, reason: $reason, step: $step, infra: $infra)';
}


}

/// @nodoc
abstract mixin class $HaltRowCopyWith<$Res> implements $LedgerRowCopyWith<$Res> {
  factory $HaltRowCopyWith(HaltRow value, $Res Function(HaltRow) _then) = _$HaltRowCopyWithImpl;
@override @useResult
$Res call({
 DateTime? ts, String where, String reason, String step, bool infra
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
@override @pragma('vm:prefer-inline') $Res call({Object? ts = freezed,Object? where = null,Object? reason = null,Object? step = null,Object? infra = null,}) {
  return _then(HaltRow(
ts: freezed == ts ? _self.ts : ts // ignore: cast_nullable_to_non_nullable
as DateTime?,where: null == where ? _self.where : where // ignore: cast_nullable_to_non_nullable
as String,reason: null == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String,step: null == step ? _self.step : step // ignore: cast_nullable_to_non_nullable
as String,infra: null == infra ? _self.infra : infra // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc


class RulingRow extends LedgerRow {
  const RulingRow({this.ts, required this.step, required this.verdict}): super._();
  

@override final  DateTime? ts;
 final  String step;
 final  String verdict;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RulingRowCopyWith<RulingRow> get copyWith => _$RulingRowCopyWithImpl<RulingRow>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is RulingRow&&(identical(other.ts, ts) || other.ts == ts)&&(identical(other.step, step) || other.step == step)&&(identical(other.verdict, verdict) || other.verdict == verdict));
}


@override
int get hashCode {
    return Object.hash(runtimeType,ts,step,verdict);
}

@override
String toString() {
    return 'LedgerRow.ruling(ts: $ts, step: $step, verdict: $verdict)';
}


}

/// @nodoc
abstract mixin class $RulingRowCopyWith<$Res> implements $LedgerRowCopyWith<$Res> {
  factory $RulingRowCopyWith(RulingRow value, $Res Function(RulingRow) _then) = _$RulingRowCopyWithImpl;
@override @useResult
$Res call({
 DateTime? ts, String step, String verdict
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
@override @pragma('vm:prefer-inline') $Res call({Object? ts = freezed,Object? step = null,Object? verdict = null,}) {
  return _then(RulingRow(
ts: freezed == ts ? _self.ts : ts // ignore: cast_nullable_to_non_nullable
as DateTime?,step: null == step ? _self.step : step // ignore: cast_nullable_to_non_nullable
as String,verdict: null == verdict ? _self.verdict : verdict // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class VerdictRow extends LedgerRow {
  const VerdictRow({this.ts, required this.stage, required this.id, required this.refuted, required this.source}): super._();
  

@override final  DateTime? ts;
 final  String stage;
 final  String id;
 final  bool refuted;
 final  String source;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$VerdictRowCopyWith<VerdictRow> get copyWith => _$VerdictRowCopyWithImpl<VerdictRow>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is VerdictRow&&(identical(other.ts, ts) || other.ts == ts)&&(identical(other.stage, stage) || other.stage == stage)&&(identical(other.id, id) || other.id == id)&&(identical(other.refuted, refuted) || other.refuted == refuted)&&(identical(other.source, source) || other.source == source));
}


@override
int get hashCode {
    return Object.hash(runtimeType,ts,stage,id,refuted,source);
}

@override
String toString() {
    return 'LedgerRow.verdict(ts: $ts, stage: $stage, id: $id, refuted: $refuted, source: $source)';
}


}

/// @nodoc
abstract mixin class $VerdictRowCopyWith<$Res> implements $LedgerRowCopyWith<$Res> {
  factory $VerdictRowCopyWith(VerdictRow value, $Res Function(VerdictRow) _then) = _$VerdictRowCopyWithImpl;
@override @useResult
$Res call({
 DateTime? ts, String stage, String id, bool refuted, String source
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
@override @pragma('vm:prefer-inline') $Res call({Object? ts = freezed,Object? stage = null,Object? id = null,Object? refuted = null,Object? source = null,}) {
  return _then(VerdictRow(
ts: freezed == ts ? _self.ts : ts // ignore: cast_nullable_to_non_nullable
as DateTime?,stage: null == stage ? _self.stage : stage // ignore: cast_nullable_to_non_nullable
as String,id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,refuted: null == refuted ? _self.refuted : refuted // ignore: cast_nullable_to_non_nullable
as bool,source: null == source ? _self.source : source // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class DeferredRow extends LedgerRow {
  const DeferredRow({this.ts, required this.stage, required this.id, required this.reason}): super._();
  

@override final  DateTime? ts;
 final  String stage;
 final  String id;
 final  String reason;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$DeferredRowCopyWith<DeferredRow> get copyWith => _$DeferredRowCopyWithImpl<DeferredRow>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is DeferredRow&&(identical(other.ts, ts) || other.ts == ts)&&(identical(other.stage, stage) || other.stage == stage)&&(identical(other.id, id) || other.id == id)&&(identical(other.reason, reason) || other.reason == reason));
}


@override
int get hashCode {
    return Object.hash(runtimeType,ts,stage,id,reason);
}

@override
String toString() {
    return 'LedgerRow.deferred(ts: $ts, stage: $stage, id: $id, reason: $reason)';
}


}

/// @nodoc
abstract mixin class $DeferredRowCopyWith<$Res> implements $LedgerRowCopyWith<$Res> {
  factory $DeferredRowCopyWith(DeferredRow value, $Res Function(DeferredRow) _then) = _$DeferredRowCopyWithImpl;
@override @useResult
$Res call({
 DateTime? ts, String stage, String id, String reason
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
@override @pragma('vm:prefer-inline') $Res call({Object? ts = freezed,Object? stage = null,Object? id = null,Object? reason = null,}) {
  return _then(DeferredRow(
ts: freezed == ts ? _self.ts : ts // ignore: cast_nullable_to_non_nullable
as DateTime?,stage: null == stage ? _self.stage : stage // ignore: cast_nullable_to_non_nullable
as String,id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,reason: null == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class LessonDroppedRow extends LedgerRow {
  const LessonDroppedRow({this.ts, required this.reason, required  Map<String, Object?> entry}): _entry = entry,super._();
  

@override final  DateTime? ts;
 final  String reason;
 final  Map<String, Object?> _entry;
 Map<String, Object?> get entry {
  if (_entry is EqualUnmodifiableMapView) return _entry;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_entry);
}


/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LessonDroppedRowCopyWith<LessonDroppedRow> get copyWith => _$LessonDroppedRowCopyWithImpl<LessonDroppedRow>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is LessonDroppedRow&&(identical(other.ts, ts) || other.ts == ts)&&(identical(other.reason, reason) || other.reason == reason)&&const DeepCollectionEquality().equals(other.entry, _entry));
}


@override
int get hashCode {
    return Object.hash(runtimeType,ts,reason,const DeepCollectionEquality().hash(_entry));
}

@override
String toString() {
    return 'LedgerRow.lessonDropped(ts: $ts, reason: $reason, entry: $entry)';
}


}

/// @nodoc
abstract mixin class $LessonDroppedRowCopyWith<$Res> implements $LedgerRowCopyWith<$Res> {
  factory $LessonDroppedRowCopyWith(LessonDroppedRow value, $Res Function(LessonDroppedRow) _then) = _$LessonDroppedRowCopyWithImpl;
@override @useResult
$Res call({
 DateTime? ts, String reason, Map<String, Object?> entry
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
@override @pragma('vm:prefer-inline') $Res call({Object? ts = freezed,Object? reason = null,Object? entry = null,}) {
  return _then(LessonDroppedRow(
ts: freezed == ts ? _self.ts : ts // ignore: cast_nullable_to_non_nullable
as DateTime?,reason: null == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String,entry: null == entry ? _self._entry : entry // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>,
  ));
}


}

/// @nodoc


class RetryRow extends LedgerRow {
  const RetryRow({this.ts, required this.what, required this.attempts, required this.seconds}): super._();
  

@override final  DateTime? ts;
 final  String what;
 final  int attempts;
 final  int seconds;

/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RetryRowCopyWith<RetryRow> get copyWith => _$RetryRowCopyWithImpl<RetryRow>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is RetryRow&&(identical(other.ts, ts) || other.ts == ts)&&(identical(other.what, what) || other.what == what)&&(identical(other.attempts, attempts) || other.attempts == attempts)&&(identical(other.seconds, seconds) || other.seconds == seconds));
}


@override
int get hashCode {
    return Object.hash(runtimeType,ts,what,attempts,seconds);
}

@override
String toString() {
    return 'LedgerRow.retry(ts: $ts, what: $what, attempts: $attempts, seconds: $seconds)';
}


}

/// @nodoc
abstract mixin class $RetryRowCopyWith<$Res> implements $LedgerRowCopyWith<$Res> {
  factory $RetryRowCopyWith(RetryRow value, $Res Function(RetryRow) _then) = _$RetryRowCopyWithImpl;
@override @useResult
$Res call({
 DateTime? ts, String what, int attempts, int seconds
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
@override @pragma('vm:prefer-inline') $Res call({Object? ts = freezed,Object? what = null,Object? attempts = null,Object? seconds = null,}) {
  return _then(RetryRow(
ts: freezed == ts ? _self.ts : ts // ignore: cast_nullable_to_non_nullable
as DateTime?,what: null == what ? _self.what : what // ignore: cast_nullable_to_non_nullable
as String,attempts: null == attempts ? _self.attempts : attempts // ignore: cast_nullable_to_non_nullable
as int,seconds: null == seconds ? _self.seconds : seconds // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

/// @nodoc


class RevertedRow extends LedgerRow {
  const RevertedRow({this.ts, required  List<String> paths}): _paths = paths,super._();
  

@override final  DateTime? ts;
 final  List<String> _paths;
 List<String> get paths {
  if (_paths is EqualUnmodifiableListView) return _paths;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_paths);
}


/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RevertedRowCopyWith<RevertedRow> get copyWith => _$RevertedRowCopyWithImpl<RevertedRow>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is RevertedRow&&(identical(other.ts, ts) || other.ts == ts)&&const DeepCollectionEquality().equals(other.paths, _paths));
}


@override
int get hashCode {
    return Object.hash(runtimeType,ts,const DeepCollectionEquality().hash(_paths));
}

@override
String toString() {
    return 'LedgerRow.reverted(ts: $ts, paths: $paths)';
}


}

/// @nodoc
abstract mixin class $RevertedRowCopyWith<$Res> implements $LedgerRowCopyWith<$Res> {
  factory $RevertedRowCopyWith(RevertedRow value, $Res Function(RevertedRow) _then) = _$RevertedRowCopyWithImpl;
@override @useResult
$Res call({
 DateTime? ts, List<String> paths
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
@override @pragma('vm:prefer-inline') $Res call({Object? ts = freezed,Object? paths = null,}) {
  return _then(RevertedRow(
ts: freezed == ts ? _self.ts : ts // ignore: cast_nullable_to_non_nullable
as DateTime?,paths: null == paths ? _self._paths : paths // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}


}

/// @nodoc


class RedactedRow extends LedgerRow {
  const RedactedRow({this.ts, required this.where, required  List<String> names}): _names = names,super._();
  

@override final  DateTime? ts;
 final  String where;
 final  List<String> _names;
 List<String> get names {
  if (_names is EqualUnmodifiableListView) return _names;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_names);
}


/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RedactedRowCopyWith<RedactedRow> get copyWith => _$RedactedRowCopyWithImpl<RedactedRow>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is RedactedRow&&(identical(other.ts, ts) || other.ts == ts)&&(identical(other.where, where) || other.where == where)&&const DeepCollectionEquality().equals(other.names, _names));
}


@override
int get hashCode {
    return Object.hash(runtimeType,ts,where,const DeepCollectionEquality().hash(_names));
}

@override
String toString() {
    return 'LedgerRow.redacted(ts: $ts, where: $where, names: $names)';
}


}

/// @nodoc
abstract mixin class $RedactedRowCopyWith<$Res> implements $LedgerRowCopyWith<$Res> {
  factory $RedactedRowCopyWith(RedactedRow value, $Res Function(RedactedRow) _then) = _$RedactedRowCopyWithImpl;
@override @useResult
$Res call({
 DateTime? ts, String where, List<String> names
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
@override @pragma('vm:prefer-inline') $Res call({Object? ts = freezed,Object? where = null,Object? names = null,}) {
  return _then(RedactedRow(
ts: freezed == ts ? _self.ts : ts // ignore: cast_nullable_to_non_nullable
as DateTime?,where: null == where ? _self.where : where // ignore: cast_nullable_to_non_nullable
as String,names: null == names ? _self._names : names // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}


}

/// @nodoc


class UnknownRow extends LedgerRow {
  const UnknownRow({this.ts, required  Map<String, Object?> raw}): _raw = raw,super._();
  

@override final  DateTime? ts;
 final  Map<String, Object?> _raw;
 Map<String, Object?> get raw {
  if (_raw is EqualUnmodifiableMapView) return _raw;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_raw);
}


/// Create a copy of LedgerRow
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$UnknownRowCopyWith<UnknownRow> get copyWith => _$UnknownRowCopyWithImpl<UnknownRow>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is UnknownRow&&(identical(other.ts, ts) || other.ts == ts)&&const DeepCollectionEquality().equals(other.raw, _raw));
}


@override
int get hashCode {
    return Object.hash(runtimeType,ts,const DeepCollectionEquality().hash(_raw));
}

@override
String toString() {
    return 'LedgerRow.unknown(ts: $ts, raw: $raw)';
}


}

/// @nodoc
abstract mixin class $UnknownRowCopyWith<$Res> implements $LedgerRowCopyWith<$Res> {
  factory $UnknownRowCopyWith(UnknownRow value, $Res Function(UnknownRow) _then) = _$UnknownRowCopyWithImpl;
@override @useResult
$Res call({
 DateTime? ts, Map<String, Object?> raw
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
@override @pragma('vm:prefer-inline') $Res call({Object? ts = freezed,Object? raw = null,}) {
  return _then(UnknownRow(
ts: freezed == ts ? _self.ts : ts // ignore: cast_nullable_to_non_nullable
as DateTime?,raw: null == raw ? _self._raw : raw // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>,
  ));
}


}

// dart format on
