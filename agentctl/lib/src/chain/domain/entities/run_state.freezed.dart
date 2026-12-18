// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'run_state.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$RunState {

 String get baseRef; String get prBase; Plan? get plan; Chain? get chain; List<TrailerCommit> get commits; PullRequest? get pr; Issue? get chainIssue; String get stackLine; int? get featureIssue; String get lessonsAdded; GateOverride? get pendingOverride; String? get overrideReason; AgentOutcome? get lastAgent; String? get retryUnit; bool get retryExhausted; bool get haltStale; String get currentKey; bool get interruptRecorded; List<String> get mutationNotes;
/// Create a copy of RunState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RunStateCopyWith<RunState> get copyWith => _$RunStateCopyWithImpl<RunState>(this as RunState, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as RunState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is RunState&&(identical(other.baseRef, _this.baseRef) || other.baseRef == _this.baseRef)&&(identical(other.prBase, _this.prBase) || other.prBase == _this.prBase)&&(identical(other.plan, _this.plan) || other.plan == _this.plan)&&(identical(other.chain, _this.chain) || other.chain == _this.chain)&&const DeepCollectionEquality().equals(other.commits, _this.commits)&&(identical(other.pr, _this.pr) || other.pr == _this.pr)&&(identical(other.chainIssue, _this.chainIssue) || other.chainIssue == _this.chainIssue)&&(identical(other.stackLine, _this.stackLine) || other.stackLine == _this.stackLine)&&(identical(other.featureIssue, _this.featureIssue) || other.featureIssue == _this.featureIssue)&&(identical(other.lessonsAdded, _this.lessonsAdded) || other.lessonsAdded == _this.lessonsAdded)&&(identical(other.pendingOverride, _this.pendingOverride) || other.pendingOverride == _this.pendingOverride)&&(identical(other.overrideReason, _this.overrideReason) || other.overrideReason == _this.overrideReason)&&(identical(other.lastAgent, _this.lastAgent) || other.lastAgent == _this.lastAgent)&&(identical(other.retryUnit, _this.retryUnit) || other.retryUnit == _this.retryUnit)&&(identical(other.retryExhausted, _this.retryExhausted) || other.retryExhausted == _this.retryExhausted)&&(identical(other.haltStale, _this.haltStale) || other.haltStale == _this.haltStale)&&(identical(other.currentKey, _this.currentKey) || other.currentKey == _this.currentKey)&&(identical(other.interruptRecorded, _this.interruptRecorded) || other.interruptRecorded == _this.interruptRecorded)&&const DeepCollectionEquality().equals(other.mutationNotes, _this.mutationNotes));
}


@override
int get hashCode {
  final _this = this as RunState;
  return Object.hashAll([runtimeType,_this.baseRef,_this.prBase,_this.plan,_this.chain,const DeepCollectionEquality().hash(_this.commits),_this.pr,_this.chainIssue,_this.stackLine,_this.featureIssue,_this.lessonsAdded,_this.pendingOverride,_this.overrideReason,_this.lastAgent,_this.retryUnit,_this.retryExhausted,_this.haltStale,_this.currentKey,_this.interruptRecorded,const DeepCollectionEquality().hash(_this.mutationNotes)]);
}

@override
String toString() {
  final _this = this as RunState;
  return 'RunState(baseRef: ${_this.baseRef}, prBase: ${_this.prBase}, plan: ${_this.plan}, chain: ${_this.chain}, commits: ${_this.commits}, pr: ${_this.pr}, chainIssue: ${_this.chainIssue}, stackLine: ${_this.stackLine}, featureIssue: ${_this.featureIssue}, lessonsAdded: ${_this.lessonsAdded}, pendingOverride: ${_this.pendingOverride}, overrideReason: ${_this.overrideReason}, lastAgent: ${_this.lastAgent}, retryUnit: ${_this.retryUnit}, retryExhausted: ${_this.retryExhausted}, haltStale: ${_this.haltStale}, currentKey: ${_this.currentKey}, interruptRecorded: ${_this.interruptRecorded}, mutationNotes: ${_this.mutationNotes})';
}


}

/// @nodoc
abstract mixin class $RunStateCopyWith<$Res>  {
  factory $RunStateCopyWith(RunState value, $Res Function(RunState) _then) = _$RunStateCopyWithImpl;
@useResult
$Res call({
 String baseRef, String prBase, Plan? plan, Chain? chain, List<TrailerCommit> commits, PullRequest? pr, Issue? chainIssue, String stackLine, int? featureIssue, String lessonsAdded, GateOverride? pendingOverride, String? overrideReason, AgentOutcome? lastAgent, String? retryUnit, bool retryExhausted, bool haltStale, String currentKey, bool interruptRecorded, List<String> mutationNotes
});


$PullRequestCopyWith<$Res>? get pr;$IssueCopyWith<$Res>? get chainIssue;$AgentOutcomeCopyWith<$Res>? get lastAgent;

}
/// @nodoc
class _$RunStateCopyWithImpl<$Res>
    implements $RunStateCopyWith<$Res> {
  _$RunStateCopyWithImpl(this._self, this._then);

  final RunState _self;
  final $Res Function(RunState) _then;

/// Create a copy of RunState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? baseRef = null,Object? prBase = null,Object? plan = freezed,Object? chain = freezed,Object? commits = null,Object? pr = freezed,Object? chainIssue = freezed,Object? stackLine = null,Object? featureIssue = freezed,Object? lessonsAdded = null,Object? pendingOverride = freezed,Object? overrideReason = freezed,Object? lastAgent = freezed,Object? retryUnit = freezed,Object? retryExhausted = null,Object? haltStale = null,Object? currentKey = null,Object? interruptRecorded = null,Object? mutationNotes = null,}) {
  return _then(RunState(
baseRef: null == baseRef ? _self.baseRef : baseRef // ignore: cast_nullable_to_non_nullable
as String,prBase: null == prBase ? _self.prBase : prBase // ignore: cast_nullable_to_non_nullable
as String,plan: freezed == plan ? _self.plan : plan // ignore: cast_nullable_to_non_nullable
as Plan?,chain: freezed == chain ? _self.chain : chain // ignore: cast_nullable_to_non_nullable
as Chain?,commits: null == commits ? _self.commits : commits // ignore: cast_nullable_to_non_nullable
as List<TrailerCommit>,pr: freezed == pr ? _self.pr : pr // ignore: cast_nullable_to_non_nullable
as PullRequest?,chainIssue: freezed == chainIssue ? _self.chainIssue : chainIssue // ignore: cast_nullable_to_non_nullable
as Issue?,stackLine: null == stackLine ? _self.stackLine : stackLine // ignore: cast_nullable_to_non_nullable
as String,featureIssue: freezed == featureIssue ? _self.featureIssue : featureIssue // ignore: cast_nullable_to_non_nullable
as int?,lessonsAdded: null == lessonsAdded ? _self.lessonsAdded : lessonsAdded // ignore: cast_nullable_to_non_nullable
as String,pendingOverride: freezed == pendingOverride ? _self.pendingOverride : pendingOverride // ignore: cast_nullable_to_non_nullable
as GateOverride?,overrideReason: freezed == overrideReason ? _self.overrideReason : overrideReason // ignore: cast_nullable_to_non_nullable
as String?,lastAgent: freezed == lastAgent ? _self.lastAgent : lastAgent // ignore: cast_nullable_to_non_nullable
as AgentOutcome?,retryUnit: freezed == retryUnit ? _self.retryUnit : retryUnit // ignore: cast_nullable_to_non_nullable
as String?,retryExhausted: null == retryExhausted ? _self.retryExhausted : retryExhausted // ignore: cast_nullable_to_non_nullable
as bool,haltStale: null == haltStale ? _self.haltStale : haltStale // ignore: cast_nullable_to_non_nullable
as bool,currentKey: null == currentKey ? _self.currentKey : currentKey // ignore: cast_nullable_to_non_nullable
as String,interruptRecorded: null == interruptRecorded ? _self.interruptRecorded : interruptRecorded // ignore: cast_nullable_to_non_nullable
as bool,mutationNotes: null == mutationNotes ? _self.mutationNotes : mutationNotes // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}
/// Create a copy of RunState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$PullRequestCopyWith<$Res>? get pr {
    if (_self.pr == null) {
    return null;
  }

  return $PullRequestCopyWith<$Res>(_self.pr!, (value) {
    return _then(_self.copyWith(pr: value));
  });
}/// Create a copy of RunState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$IssueCopyWith<$Res>? get chainIssue {
    if (_self.chainIssue == null) {
    return null;
  }

  return $IssueCopyWith<$Res>(_self.chainIssue!, (value) {
    return _then(_self.copyWith(chainIssue: value));
  });
}/// Create a copy of RunState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$AgentOutcomeCopyWith<$Res>? get lastAgent {
    if (_self.lastAgent == null) {
    return null;
  }

  return $AgentOutcomeCopyWith<$Res>(_self.lastAgent!, (value) {
    return _then(_self.copyWith(lastAgent: value));
  });
}
}


/// Adds pattern-matching-related methods to [RunState].
extension RunStatePatterns on RunState {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _RunState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _RunState() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _RunState value)  $default,){
final _that = this;
switch (_that) {
case _RunState():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _RunState value)?  $default,){
final _that = this;
switch (_that) {
case _RunState() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String baseRef,  String prBase,  Plan? plan,  Chain? chain,  List<TrailerCommit> commits,  PullRequest? pr,  Issue? chainIssue,  String stackLine,  int? featureIssue,  String lessonsAdded,  GateOverride? pendingOverride,  String? overrideReason,  AgentOutcome? lastAgent,  String? retryUnit,  bool retryExhausted,  bool haltStale,  String currentKey,  bool interruptRecorded,  List<String> mutationNotes)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _RunState() when $default != null:
return $default(_that.baseRef,_that.prBase,_that.plan,_that.chain,_that.commits,_that.pr,_that.chainIssue,_that.stackLine,_that.featureIssue,_that.lessonsAdded,_that.pendingOverride,_that.overrideReason,_that.lastAgent,_that.retryUnit,_that.retryExhausted,_that.haltStale,_that.currentKey,_that.interruptRecorded,_that.mutationNotes);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String baseRef,  String prBase,  Plan? plan,  Chain? chain,  List<TrailerCommit> commits,  PullRequest? pr,  Issue? chainIssue,  String stackLine,  int? featureIssue,  String lessonsAdded,  GateOverride? pendingOverride,  String? overrideReason,  AgentOutcome? lastAgent,  String? retryUnit,  bool retryExhausted,  bool haltStale,  String currentKey,  bool interruptRecorded,  List<String> mutationNotes)  $default,) {final _that = this;
switch (_that) {
case _RunState():
return $default(_that.baseRef,_that.prBase,_that.plan,_that.chain,_that.commits,_that.pr,_that.chainIssue,_that.stackLine,_that.featureIssue,_that.lessonsAdded,_that.pendingOverride,_that.overrideReason,_that.lastAgent,_that.retryUnit,_that.retryExhausted,_that.haltStale,_that.currentKey,_that.interruptRecorded,_that.mutationNotes);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String baseRef,  String prBase,  Plan? plan,  Chain? chain,  List<TrailerCommit> commits,  PullRequest? pr,  Issue? chainIssue,  String stackLine,  int? featureIssue,  String lessonsAdded,  GateOverride? pendingOverride,  String? overrideReason,  AgentOutcome? lastAgent,  String? retryUnit,  bool retryExhausted,  bool haltStale,  String currentKey,  bool interruptRecorded,  List<String> mutationNotes)?  $default,) {final _that = this;
switch (_that) {
case _RunState() when $default != null:
return $default(_that.baseRef,_that.prBase,_that.plan,_that.chain,_that.commits,_that.pr,_that.chainIssue,_that.stackLine,_that.featureIssue,_that.lessonsAdded,_that.pendingOverride,_that.overrideReason,_that.lastAgent,_that.retryUnit,_that.retryExhausted,_that.haltStale,_that.currentKey,_that.interruptRecorded,_that.mutationNotes);case _:
  return null;

}
}

}

/// @nodoc


class _RunState implements RunState {
  const _RunState({required this.baseRef, required this.prBase, this.plan, this.chain,  List<TrailerCommit> commits = const <TrailerCommit>[], this.pr, this.chainIssue, this.stackLine = '', this.featureIssue, this.lessonsAdded = '', this.pendingOverride, this.overrideReason, this.lastAgent, this.retryUnit, this.retryExhausted = false, this.haltStale = false, this.currentKey = '', this.interruptRecorded = false,  List<String> mutationNotes = const <String>[]}): _commits = commits,_mutationNotes = mutationNotes;
  

@override final  String baseRef;
@override final  String prBase;
@override final  Plan? plan;
@override final  Chain? chain;
 final  List<TrailerCommit> _commits;
@override@JsonKey() List<TrailerCommit> get commits {
  if (_commits is EqualUnmodifiableListView) return _commits;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_commits);
}

@override final  PullRequest? pr;
@override final  Issue? chainIssue;
@override@JsonKey() final  String stackLine;
@override final  int? featureIssue;
@override@JsonKey() final  String lessonsAdded;
@override final  GateOverride? pendingOverride;
@override final  String? overrideReason;
@override final  AgentOutcome? lastAgent;
@override final  String? retryUnit;
@override@JsonKey() final  bool retryExhausted;
@override@JsonKey() final  bool haltStale;
@override@JsonKey() final  String currentKey;
@override@JsonKey() final  bool interruptRecorded;
 final  List<String> _mutationNotes;
@override@JsonKey() List<String> get mutationNotes {
  if (_mutationNotes is EqualUnmodifiableListView) return _mutationNotes;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_mutationNotes);
}


/// Create a copy of RunState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$RunStateCopyWith<_RunState> get copyWith => __$RunStateCopyWithImpl<_RunState>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _RunState&&(identical(other.baseRef, baseRef) || other.baseRef == baseRef)&&(identical(other.prBase, prBase) || other.prBase == prBase)&&(identical(other.plan, plan) || other.plan == plan)&&(identical(other.chain, chain) || other.chain == chain)&&const DeepCollectionEquality().equals(other.commits, _commits)&&(identical(other.pr, pr) || other.pr == pr)&&(identical(other.chainIssue, chainIssue) || other.chainIssue == chainIssue)&&(identical(other.stackLine, stackLine) || other.stackLine == stackLine)&&(identical(other.featureIssue, featureIssue) || other.featureIssue == featureIssue)&&(identical(other.lessonsAdded, lessonsAdded) || other.lessonsAdded == lessonsAdded)&&(identical(other.pendingOverride, pendingOverride) || other.pendingOverride == pendingOverride)&&(identical(other.overrideReason, overrideReason) || other.overrideReason == overrideReason)&&(identical(other.lastAgent, lastAgent) || other.lastAgent == lastAgent)&&(identical(other.retryUnit, retryUnit) || other.retryUnit == retryUnit)&&(identical(other.retryExhausted, retryExhausted) || other.retryExhausted == retryExhausted)&&(identical(other.haltStale, haltStale) || other.haltStale == haltStale)&&(identical(other.currentKey, currentKey) || other.currentKey == currentKey)&&(identical(other.interruptRecorded, interruptRecorded) || other.interruptRecorded == interruptRecorded)&&const DeepCollectionEquality().equals(other.mutationNotes, _mutationNotes));
}


@override
int get hashCode {
    return Object.hashAll([runtimeType,baseRef,prBase,plan,chain,const DeepCollectionEquality().hash(_commits),pr,chainIssue,stackLine,featureIssue,lessonsAdded,pendingOverride,overrideReason,lastAgent,retryUnit,retryExhausted,haltStale,currentKey,interruptRecorded,const DeepCollectionEquality().hash(_mutationNotes)]);
}

@override
String toString() {
    return 'RunState(baseRef: $baseRef, prBase: $prBase, plan: $plan, chain: $chain, commits: $commits, pr: $pr, chainIssue: $chainIssue, stackLine: $stackLine, featureIssue: $featureIssue, lessonsAdded: $lessonsAdded, pendingOverride: $pendingOverride, overrideReason: $overrideReason, lastAgent: $lastAgent, retryUnit: $retryUnit, retryExhausted: $retryExhausted, haltStale: $haltStale, currentKey: $currentKey, interruptRecorded: $interruptRecorded, mutationNotes: $mutationNotes)';
}


}

/// @nodoc
abstract mixin class _$RunStateCopyWith<$Res> implements $RunStateCopyWith<$Res> {
  factory _$RunStateCopyWith(_RunState value, $Res Function(_RunState) _then) = __$RunStateCopyWithImpl;
@override @useResult
$Res call({
 String baseRef, String prBase, Plan? plan, Chain? chain, List<TrailerCommit> commits, PullRequest? pr, Issue? chainIssue, String stackLine, int? featureIssue, String lessonsAdded, GateOverride? pendingOverride, String? overrideReason, AgentOutcome? lastAgent, String? retryUnit, bool retryExhausted, bool haltStale, String currentKey, bool interruptRecorded, List<String> mutationNotes
});


@override $PullRequestCopyWith<$Res>? get pr;@override $IssueCopyWith<$Res>? get chainIssue;@override $AgentOutcomeCopyWith<$Res>? get lastAgent;

}
/// @nodoc
class __$RunStateCopyWithImpl<$Res>
    implements _$RunStateCopyWith<$Res> {
  __$RunStateCopyWithImpl(this._self, this._then);

  final _RunState _self;
  final $Res Function(_RunState) _then;

/// Create a copy of RunState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? baseRef = null,Object? prBase = null,Object? plan = freezed,Object? chain = freezed,Object? commits = null,Object? pr = freezed,Object? chainIssue = freezed,Object? stackLine = null,Object? featureIssue = freezed,Object? lessonsAdded = null,Object? pendingOverride = freezed,Object? overrideReason = freezed,Object? lastAgent = freezed,Object? retryUnit = freezed,Object? retryExhausted = null,Object? haltStale = null,Object? currentKey = null,Object? interruptRecorded = null,Object? mutationNotes = null,}) {
  return _then(_RunState(
baseRef: null == baseRef ? _self.baseRef : baseRef // ignore: cast_nullable_to_non_nullable
as String,prBase: null == prBase ? _self.prBase : prBase // ignore: cast_nullable_to_non_nullable
as String,plan: freezed == plan ? _self.plan : plan // ignore: cast_nullable_to_non_nullable
as Plan?,chain: freezed == chain ? _self.chain : chain // ignore: cast_nullable_to_non_nullable
as Chain?,commits: null == commits ? _self._commits : commits // ignore: cast_nullable_to_non_nullable
as List<TrailerCommit>,pr: freezed == pr ? _self.pr : pr // ignore: cast_nullable_to_non_nullable
as PullRequest?,chainIssue: freezed == chainIssue ? _self.chainIssue : chainIssue // ignore: cast_nullable_to_non_nullable
as Issue?,stackLine: null == stackLine ? _self.stackLine : stackLine // ignore: cast_nullable_to_non_nullable
as String,featureIssue: freezed == featureIssue ? _self.featureIssue : featureIssue // ignore: cast_nullable_to_non_nullable
as int?,lessonsAdded: null == lessonsAdded ? _self.lessonsAdded : lessonsAdded // ignore: cast_nullable_to_non_nullable
as String,pendingOverride: freezed == pendingOverride ? _self.pendingOverride : pendingOverride // ignore: cast_nullable_to_non_nullable
as GateOverride?,overrideReason: freezed == overrideReason ? _self.overrideReason : overrideReason // ignore: cast_nullable_to_non_nullable
as String?,lastAgent: freezed == lastAgent ? _self.lastAgent : lastAgent // ignore: cast_nullable_to_non_nullable
as AgentOutcome?,retryUnit: freezed == retryUnit ? _self.retryUnit : retryUnit // ignore: cast_nullable_to_non_nullable
as String?,retryExhausted: null == retryExhausted ? _self.retryExhausted : retryExhausted // ignore: cast_nullable_to_non_nullable
as bool,haltStale: null == haltStale ? _self.haltStale : haltStale // ignore: cast_nullable_to_non_nullable
as bool,currentKey: null == currentKey ? _self.currentKey : currentKey // ignore: cast_nullable_to_non_nullable
as String,interruptRecorded: null == interruptRecorded ? _self.interruptRecorded : interruptRecorded // ignore: cast_nullable_to_non_nullable
as bool,mutationNotes: null == mutationNotes ? _self._mutationNotes : mutationNotes // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}

/// Create a copy of RunState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$PullRequestCopyWith<$Res>? get pr {
    if (_self.pr == null) {
    return null;
  }

  return $PullRequestCopyWith<$Res>(_self.pr!, (value) {
    return _then(_self.copyWith(pr: value));
  });
}/// Create a copy of RunState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$IssueCopyWith<$Res>? get chainIssue {
    if (_self.chainIssue == null) {
    return null;
  }

  return $IssueCopyWith<$Res>(_self.chainIssue!, (value) {
    return _then(_self.copyWith(chainIssue: value));
  });
}/// Create a copy of RunState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$AgentOutcomeCopyWith<$Res>? get lastAgent {
    if (_self.lastAgent == null) {
    return null;
  }

  return $AgentOutcomeCopyWith<$Res>(_self.lastAgent!, (value) {
    return _then(_self.copyWith(lastAgent: value));
  });
}
}

// dart format on
