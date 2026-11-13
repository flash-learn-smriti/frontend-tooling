// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'agent_entities.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$AgentOutcome {

 String get sessionId; bool get isError;/// `success`, `error_max_turns`, `error_during_execution`, … or `crash`
/// when the process died without a result.
 String get subtype; Map<String, Object?>? get structured; String get text; Usage get usage; double get costUsd; int get turns; int get durationMs; int? get apiErrorStatus;/// Set when the plan's usage limit rejected a request, from the stream's
/// `rate_limit_event`.
 DateTime? get rateLimitedUntil; List<String> get denials; int get exitCode;/// API calls the run made, and the context the first and largest sent.
 int get calls; int get firstContext; int get peakContext;/// Tool name → calls.
 Map<String, int> get tools;/// Which watchdog limit stopped a `timeout` run: `idle` or `max`.
 String? get watchdog;
/// Create a copy of AgentOutcome
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AgentOutcomeCopyWith<AgentOutcome> get copyWith => _$AgentOutcomeCopyWithImpl<AgentOutcome>(this as AgentOutcome, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as AgentOutcome;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AgentOutcome&&(identical(other.sessionId, _this.sessionId) || other.sessionId == _this.sessionId)&&(identical(other.isError, _this.isError) || other.isError == _this.isError)&&(identical(other.subtype, _this.subtype) || other.subtype == _this.subtype)&&const DeepCollectionEquality().equals(other.structured, _this.structured)&&(identical(other.text, _this.text) || other.text == _this.text)&&(identical(other.usage, _this.usage) || other.usage == _this.usage)&&(identical(other.costUsd, _this.costUsd) || other.costUsd == _this.costUsd)&&(identical(other.turns, _this.turns) || other.turns == _this.turns)&&(identical(other.durationMs, _this.durationMs) || other.durationMs == _this.durationMs)&&(identical(other.apiErrorStatus, _this.apiErrorStatus) || other.apiErrorStatus == _this.apiErrorStatus)&&(identical(other.rateLimitedUntil, _this.rateLimitedUntil) || other.rateLimitedUntil == _this.rateLimitedUntil)&&const DeepCollectionEquality().equals(other.denials, _this.denials)&&(identical(other.exitCode, _this.exitCode) || other.exitCode == _this.exitCode)&&(identical(other.calls, _this.calls) || other.calls == _this.calls)&&(identical(other.firstContext, _this.firstContext) || other.firstContext == _this.firstContext)&&(identical(other.peakContext, _this.peakContext) || other.peakContext == _this.peakContext)&&const DeepCollectionEquality().equals(other.tools, _this.tools)&&(identical(other.watchdog, _this.watchdog) || other.watchdog == _this.watchdog));
}


@override
int get hashCode {
  final _this = this as AgentOutcome;
  return Object.hash(runtimeType,_this.sessionId,_this.isError,_this.subtype,const DeepCollectionEquality().hash(_this.structured),_this.text,_this.usage,_this.costUsd,_this.turns,_this.durationMs,_this.apiErrorStatus,_this.rateLimitedUntil,const DeepCollectionEquality().hash(_this.denials),_this.exitCode,_this.calls,_this.firstContext,_this.peakContext,const DeepCollectionEquality().hash(_this.tools),_this.watchdog);
}

@override
String toString() {
  final _this = this as AgentOutcome;
  return 'AgentOutcome(sessionId: ${_this.sessionId}, isError: ${_this.isError}, subtype: ${_this.subtype}, structured: ${_this.structured}, text: ${_this.text}, usage: ${_this.usage}, costUsd: ${_this.costUsd}, turns: ${_this.turns}, durationMs: ${_this.durationMs}, apiErrorStatus: ${_this.apiErrorStatus}, rateLimitedUntil: ${_this.rateLimitedUntil}, denials: ${_this.denials}, exitCode: ${_this.exitCode}, calls: ${_this.calls}, firstContext: ${_this.firstContext}, peakContext: ${_this.peakContext}, tools: ${_this.tools}, watchdog: ${_this.watchdog})';
}


}

/// @nodoc
abstract mixin class $AgentOutcomeCopyWith<$Res>  {
  factory $AgentOutcomeCopyWith(AgentOutcome value, $Res Function(AgentOutcome) _then) = _$AgentOutcomeCopyWithImpl;
@useResult
$Res call({
 String sessionId, bool isError, String subtype, Map<String, Object?>? structured, String text, Usage usage, double costUsd, int turns, int durationMs, int? apiErrorStatus, DateTime? rateLimitedUntil, List<String> denials, int exitCode, int calls, int firstContext, int peakContext, Map<String, int> tools, String? watchdog
});




}
/// @nodoc
class _$AgentOutcomeCopyWithImpl<$Res>
    implements $AgentOutcomeCopyWith<$Res> {
  _$AgentOutcomeCopyWithImpl(this._self, this._then);

  final AgentOutcome _self;
  final $Res Function(AgentOutcome) _then;

/// Create a copy of AgentOutcome
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? sessionId = null,Object? isError = null,Object? subtype = null,Object? structured = freezed,Object? text = null,Object? usage = null,Object? costUsd = null,Object? turns = null,Object? durationMs = null,Object? apiErrorStatus = freezed,Object? rateLimitedUntil = freezed,Object? denials = null,Object? exitCode = null,Object? calls = null,Object? firstContext = null,Object? peakContext = null,Object? tools = null,Object? watchdog = freezed,}) {
  return _then(AgentOutcome(
sessionId: null == sessionId ? _self.sessionId : sessionId // ignore: cast_nullable_to_non_nullable
as String,isError: null == isError ? _self.isError : isError // ignore: cast_nullable_to_non_nullable
as bool,subtype: null == subtype ? _self.subtype : subtype // ignore: cast_nullable_to_non_nullable
as String,structured: freezed == structured ? _self.structured : structured // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>?,text: null == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String,usage: null == usage ? _self.usage : usage // ignore: cast_nullable_to_non_nullable
as Usage,costUsd: null == costUsd ? _self.costUsd : costUsd // ignore: cast_nullable_to_non_nullable
as double,turns: null == turns ? _self.turns : turns // ignore: cast_nullable_to_non_nullable
as int,durationMs: null == durationMs ? _self.durationMs : durationMs // ignore: cast_nullable_to_non_nullable
as int,apiErrorStatus: freezed == apiErrorStatus ? _self.apiErrorStatus : apiErrorStatus // ignore: cast_nullable_to_non_nullable
as int?,rateLimitedUntil: freezed == rateLimitedUntil ? _self.rateLimitedUntil : rateLimitedUntil // ignore: cast_nullable_to_non_nullable
as DateTime?,denials: null == denials ? _self.denials : denials // ignore: cast_nullable_to_non_nullable
as List<String>,exitCode: null == exitCode ? _self.exitCode : exitCode // ignore: cast_nullable_to_non_nullable
as int,calls: null == calls ? _self.calls : calls // ignore: cast_nullable_to_non_nullable
as int,firstContext: null == firstContext ? _self.firstContext : firstContext // ignore: cast_nullable_to_non_nullable
as int,peakContext: null == peakContext ? _self.peakContext : peakContext // ignore: cast_nullable_to_non_nullable
as int,tools: null == tools ? _self.tools : tools // ignore: cast_nullable_to_non_nullable
as Map<String, int>,watchdog: freezed == watchdog ? _self.watchdog : watchdog // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [AgentOutcome].
extension AgentOutcomePatterns on AgentOutcome {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AgentOutcome value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AgentOutcome() when $default != null:
return $default(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AgentOutcome value)  $default,){
final _that = this;
switch (_that) {
case _AgentOutcome():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AgentOutcome value)?  $default,){
final _that = this;
switch (_that) {
case _AgentOutcome() when $default != null:
return $default(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String sessionId,  bool isError,  String subtype,  Map<String, Object?>? structured,  String text,  Usage usage,  double costUsd,  int turns,  int durationMs,  int? apiErrorStatus,  DateTime? rateLimitedUntil,  List<String> denials,  int exitCode,  int calls,  int firstContext,  int peakContext,  Map<String, int> tools,  String? watchdog)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AgentOutcome() when $default != null:
return $default(_that.sessionId,_that.isError,_that.subtype,_that.structured,_that.text,_that.usage,_that.costUsd,_that.turns,_that.durationMs,_that.apiErrorStatus,_that.rateLimitedUntil,_that.denials,_that.exitCode,_that.calls,_that.firstContext,_that.peakContext,_that.tools,_that.watchdog);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String sessionId,  bool isError,  String subtype,  Map<String, Object?>? structured,  String text,  Usage usage,  double costUsd,  int turns,  int durationMs,  int? apiErrorStatus,  DateTime? rateLimitedUntil,  List<String> denials,  int exitCode,  int calls,  int firstContext,  int peakContext,  Map<String, int> tools,  String? watchdog)  $default,) {final _that = this;
switch (_that) {
case _AgentOutcome():
return $default(_that.sessionId,_that.isError,_that.subtype,_that.structured,_that.text,_that.usage,_that.costUsd,_that.turns,_that.durationMs,_that.apiErrorStatus,_that.rateLimitedUntil,_that.denials,_that.exitCode,_that.calls,_that.firstContext,_that.peakContext,_that.tools,_that.watchdog);case _:
  throw StateError('Unexpected subclass');

}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String sessionId,  bool isError,  String subtype,  Map<String, Object?>? structured,  String text,  Usage usage,  double costUsd,  int turns,  int durationMs,  int? apiErrorStatus,  DateTime? rateLimitedUntil,  List<String> denials,  int exitCode,  int calls,  int firstContext,  int peakContext,  Map<String, int> tools,  String? watchdog)?  $default,) {final _that = this;
switch (_that) {
case _AgentOutcome() when $default != null:
return $default(_that.sessionId,_that.isError,_that.subtype,_that.structured,_that.text,_that.usage,_that.costUsd,_that.turns,_that.durationMs,_that.apiErrorStatus,_that.rateLimitedUntil,_that.denials,_that.exitCode,_that.calls,_that.firstContext,_that.peakContext,_that.tools,_that.watchdog);case _:
  return null;

}
}

}

/// @nodoc


class _AgentOutcome extends AgentOutcome {
  const _AgentOutcome({required this.sessionId, this.isError = false, this.subtype = '',  Map<String, Object?>? structured, this.text = '', this.usage = const Usage(), this.costUsd = 0, this.turns = 0, this.durationMs = 0, this.apiErrorStatus, this.rateLimitedUntil,  List<String> denials = const [], this.exitCode = 0, this.calls = 0, this.firstContext = 0, this.peakContext = 0,  Map<String, int> tools = const {}, this.watchdog}): _structured = structured,_denials = denials,_tools = tools,super._();
  

@override final  String sessionId;
@override@JsonKey() final  bool isError;
/// `success`, `error_max_turns`, `error_during_execution`, … or `crash`
/// when the process died without a result.
@override@JsonKey() final  String subtype;
 final  Map<String, Object?>? _structured;
@override Map<String, Object?>? get structured {
  final value = _structured;
  if (value == null) return null;
  if (_structured is EqualUnmodifiableMapView) return _structured;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(value);
}

@override@JsonKey() final  String text;
@override@JsonKey() final  Usage usage;
@override@JsonKey() final  double costUsd;
@override@JsonKey() final  int turns;
@override@JsonKey() final  int durationMs;
@override final  int? apiErrorStatus;
/// Set when the plan's usage limit rejected a request, from the stream's
/// `rate_limit_event`.
@override final  DateTime? rateLimitedUntil;
 final  List<String> _denials;
@override@JsonKey() List<String> get denials {
  if (_denials is EqualUnmodifiableListView) return _denials;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_denials);
}

@override@JsonKey() final  int exitCode;
/// API calls the run made, and the context the first and largest sent.
@override@JsonKey() final  int calls;
@override@JsonKey() final  int firstContext;
@override@JsonKey() final  int peakContext;
/// Tool name → calls.
 final  Map<String, int> _tools;
/// Tool name → calls.
@override@JsonKey() Map<String, int> get tools {
  if (_tools is EqualUnmodifiableMapView) return _tools;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_tools);
}

/// Which watchdog limit stopped a `timeout` run: `idle` or `max`.
@override final  String? watchdog;

/// Create a copy of AgentOutcome
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AgentOutcomeCopyWith<_AgentOutcome> get copyWith => __$AgentOutcomeCopyWithImpl<_AgentOutcome>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _AgentOutcome&&(identical(other.sessionId, sessionId) || other.sessionId == sessionId)&&(identical(other.isError, isError) || other.isError == isError)&&(identical(other.subtype, subtype) || other.subtype == subtype)&&const DeepCollectionEquality().equals(other.structured, _structured)&&(identical(other.text, text) || other.text == text)&&(identical(other.usage, usage) || other.usage == usage)&&(identical(other.costUsd, costUsd) || other.costUsd == costUsd)&&(identical(other.turns, turns) || other.turns == turns)&&(identical(other.durationMs, durationMs) || other.durationMs == durationMs)&&(identical(other.apiErrorStatus, apiErrorStatus) || other.apiErrorStatus == apiErrorStatus)&&(identical(other.rateLimitedUntil, rateLimitedUntil) || other.rateLimitedUntil == rateLimitedUntil)&&const DeepCollectionEquality().equals(other.denials, _denials)&&(identical(other.exitCode, exitCode) || other.exitCode == exitCode)&&(identical(other.calls, calls) || other.calls == calls)&&(identical(other.firstContext, firstContext) || other.firstContext == firstContext)&&(identical(other.peakContext, peakContext) || other.peakContext == peakContext)&&const DeepCollectionEquality().equals(other.tools, _tools)&&(identical(other.watchdog, watchdog) || other.watchdog == watchdog));
}


@override
int get hashCode {
    return Object.hash(runtimeType,sessionId,isError,subtype,const DeepCollectionEquality().hash(_structured),text,usage,costUsd,turns,durationMs,apiErrorStatus,rateLimitedUntil,const DeepCollectionEquality().hash(_denials),exitCode,calls,firstContext,peakContext,const DeepCollectionEquality().hash(_tools),watchdog);
}

@override
String toString() {
    return 'AgentOutcome(sessionId: $sessionId, isError: $isError, subtype: $subtype, structured: $structured, text: $text, usage: $usage, costUsd: $costUsd, turns: $turns, durationMs: $durationMs, apiErrorStatus: $apiErrorStatus, rateLimitedUntil: $rateLimitedUntil, denials: $denials, exitCode: $exitCode, calls: $calls, firstContext: $firstContext, peakContext: $peakContext, tools: $tools, watchdog: $watchdog)';
}


}

/// @nodoc
abstract mixin class _$AgentOutcomeCopyWith<$Res> implements $AgentOutcomeCopyWith<$Res> {
  factory _$AgentOutcomeCopyWith(_AgentOutcome value, $Res Function(_AgentOutcome) _then) = __$AgentOutcomeCopyWithImpl;
@override @useResult
$Res call({
 String sessionId, bool isError, String subtype, Map<String, Object?>? structured, String text, Usage usage, double costUsd, int turns, int durationMs, int? apiErrorStatus, DateTime? rateLimitedUntil, List<String> denials, int exitCode, int calls, int firstContext, int peakContext, Map<String, int> tools, String? watchdog
});




}
/// @nodoc
class __$AgentOutcomeCopyWithImpl<$Res>
    implements _$AgentOutcomeCopyWith<$Res> {
  __$AgentOutcomeCopyWithImpl(this._self, this._then);

  final _AgentOutcome _self;
  final $Res Function(_AgentOutcome) _then;

/// Create a copy of AgentOutcome
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? sessionId = null,Object? isError = null,Object? subtype = null,Object? structured = freezed,Object? text = null,Object? usage = null,Object? costUsd = null,Object? turns = null,Object? durationMs = null,Object? apiErrorStatus = freezed,Object? rateLimitedUntil = freezed,Object? denials = null,Object? exitCode = null,Object? calls = null,Object? firstContext = null,Object? peakContext = null,Object? tools = null,Object? watchdog = freezed,}) {
  return _then(_AgentOutcome(
sessionId: null == sessionId ? _self.sessionId : sessionId // ignore: cast_nullable_to_non_nullable
as String,isError: null == isError ? _self.isError : isError // ignore: cast_nullable_to_non_nullable
as bool,subtype: null == subtype ? _self.subtype : subtype // ignore: cast_nullable_to_non_nullable
as String,structured: freezed == structured ? _self._structured : structured // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>?,text: null == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String,usage: null == usage ? _self.usage : usage // ignore: cast_nullable_to_non_nullable
as Usage,costUsd: null == costUsd ? _self.costUsd : costUsd // ignore: cast_nullable_to_non_nullable
as double,turns: null == turns ? _self.turns : turns // ignore: cast_nullable_to_non_nullable
as int,durationMs: null == durationMs ? _self.durationMs : durationMs // ignore: cast_nullable_to_non_nullable
as int,apiErrorStatus: freezed == apiErrorStatus ? _self.apiErrorStatus : apiErrorStatus // ignore: cast_nullable_to_non_nullable
as int?,rateLimitedUntil: freezed == rateLimitedUntil ? _self.rateLimitedUntil : rateLimitedUntil // ignore: cast_nullable_to_non_nullable
as DateTime?,denials: null == denials ? _self._denials : denials // ignore: cast_nullable_to_non_nullable
as List<String>,exitCode: null == exitCode ? _self.exitCode : exitCode // ignore: cast_nullable_to_non_nullable
as int,calls: null == calls ? _self.calls : calls // ignore: cast_nullable_to_non_nullable
as int,firstContext: null == firstContext ? _self.firstContext : firstContext // ignore: cast_nullable_to_non_nullable
as int,peakContext: null == peakContext ? _self.peakContext : peakContext // ignore: cast_nullable_to_non_nullable
as int,tools: null == tools ? _self._tools : tools // ignore: cast_nullable_to_non_nullable
as Map<String, int>,watchdog: freezed == watchdog ? _self.watchdog : watchdog // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

// dart format on
