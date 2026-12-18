// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'run_context.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$RunContext {

 String get topic; int get chainNumber; bool get selfHosting; Budgets get budgets; LadderConfig get ladderConfig; String get sdk; bool get retry; String get historyPath; Log get log; DateTime get started; GateOverride? get gateOverride; TrustedRoot? get root; BoardRepositoryInterface? get board; Supervisor? get supervisor; Ledger? get ledger; Future<void> Function()? get resolveDependencies; Future<List<String>> Function()? get checkSdk;
/// Create a copy of RunContext
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RunContextCopyWith<RunContext> get copyWith => _$RunContextCopyWithImpl<RunContext>(this as RunContext, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as RunContext;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is RunContext&&(identical(other.topic, _this.topic) || other.topic == _this.topic)&&(identical(other.chainNumber, _this.chainNumber) || other.chainNumber == _this.chainNumber)&&(identical(other.selfHosting, _this.selfHosting) || other.selfHosting == _this.selfHosting)&&(identical(other.budgets, _this.budgets) || other.budgets == _this.budgets)&&(identical(other.ladderConfig, _this.ladderConfig) || other.ladderConfig == _this.ladderConfig)&&(identical(other.sdk, _this.sdk) || other.sdk == _this.sdk)&&(identical(other.retry, _this.retry) || other.retry == _this.retry)&&(identical(other.historyPath, _this.historyPath) || other.historyPath == _this.historyPath)&&(identical(other.log, _this.log) || other.log == _this.log)&&(identical(other.started, _this.started) || other.started == _this.started)&&(identical(other.gateOverride, _this.gateOverride) || other.gateOverride == _this.gateOverride)&&(identical(other.root, _this.root) || other.root == _this.root)&&(identical(other.board, _this.board) || other.board == _this.board)&&(identical(other.supervisor, _this.supervisor) || other.supervisor == _this.supervisor)&&(identical(other.ledger, _this.ledger) || other.ledger == _this.ledger)&&(identical(other.resolveDependencies, _this.resolveDependencies) || other.resolveDependencies == _this.resolveDependencies)&&(identical(other.checkSdk, _this.checkSdk) || other.checkSdk == _this.checkSdk));
}


@override
int get hashCode {
  final _this = this as RunContext;
  return Object.hash(runtimeType,_this.topic,_this.chainNumber,_this.selfHosting,_this.budgets,_this.ladderConfig,_this.sdk,_this.retry,_this.historyPath,_this.log,_this.started,_this.gateOverride,_this.root,_this.board,_this.supervisor,_this.ledger,_this.resolveDependencies,_this.checkSdk);
}

@override
String toString() {
  final _this = this as RunContext;
  return 'RunContext(topic: ${_this.topic}, chainNumber: ${_this.chainNumber}, selfHosting: ${_this.selfHosting}, budgets: ${_this.budgets}, ladderConfig: ${_this.ladderConfig}, sdk: ${_this.sdk}, retry: ${_this.retry}, historyPath: ${_this.historyPath}, log: ${_this.log}, started: ${_this.started}, gateOverride: ${_this.gateOverride}, root: ${_this.root}, board: ${_this.board}, supervisor: ${_this.supervisor}, ledger: ${_this.ledger}, resolveDependencies: ${_this.resolveDependencies}, checkSdk: ${_this.checkSdk})';
}


}

/// @nodoc
abstract mixin class $RunContextCopyWith<$Res>  {
  factory $RunContextCopyWith(RunContext value, $Res Function(RunContext) _then) = _$RunContextCopyWithImpl;
@useResult
$Res call({
 String topic, int chainNumber, bool selfHosting, Budgets budgets, LadderConfig ladderConfig, String sdk, bool retry, String historyPath, Log log, DateTime started, GateOverride? gateOverride, TrustedRoot? root, BoardRepositoryInterface? board, Supervisor? supervisor, Ledger? ledger, Future<void> Function()? resolveDependencies, Future<List<String>> Function()? checkSdk
});


$BudgetsCopyWith<$Res> get budgets;$LadderConfigCopyWith<$Res> get ladderConfig;

}
/// @nodoc
class _$RunContextCopyWithImpl<$Res>
    implements $RunContextCopyWith<$Res> {
  _$RunContextCopyWithImpl(this._self, this._then);

  final RunContext _self;
  final $Res Function(RunContext) _then;

/// Create a copy of RunContext
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? topic = null,Object? chainNumber = null,Object? selfHosting = null,Object? budgets = null,Object? ladderConfig = null,Object? sdk = null,Object? retry = null,Object? historyPath = null,Object? log = null,Object? started = null,Object? gateOverride = freezed,Object? root = freezed,Object? board = freezed,Object? supervisor = freezed,Object? ledger = freezed,Object? resolveDependencies = freezed,Object? checkSdk = freezed,}) {
  return _then(RunContext(
topic: null == topic ? _self.topic : topic // ignore: cast_nullable_to_non_nullable
as String,chainNumber: null == chainNumber ? _self.chainNumber : chainNumber // ignore: cast_nullable_to_non_nullable
as int,selfHosting: null == selfHosting ? _self.selfHosting : selfHosting // ignore: cast_nullable_to_non_nullable
as bool,budgets: null == budgets ? _self.budgets : budgets // ignore: cast_nullable_to_non_nullable
as Budgets,ladderConfig: null == ladderConfig ? _self.ladderConfig : ladderConfig // ignore: cast_nullable_to_non_nullable
as LadderConfig,sdk: null == sdk ? _self.sdk : sdk // ignore: cast_nullable_to_non_nullable
as String,retry: null == retry ? _self.retry : retry // ignore: cast_nullable_to_non_nullable
as bool,historyPath: null == historyPath ? _self.historyPath : historyPath // ignore: cast_nullable_to_non_nullable
as String,log: null == log ? _self.log : log // ignore: cast_nullable_to_non_nullable
as Log,started: null == started ? _self.started : started // ignore: cast_nullable_to_non_nullable
as DateTime,gateOverride: freezed == gateOverride ? _self.gateOverride : gateOverride // ignore: cast_nullable_to_non_nullable
as GateOverride?,root: freezed == root ? _self.root : root // ignore: cast_nullable_to_non_nullable
as TrustedRoot?,board: freezed == board ? _self.board : board // ignore: cast_nullable_to_non_nullable
as BoardRepositoryInterface?,supervisor: freezed == supervisor ? _self.supervisor : supervisor // ignore: cast_nullable_to_non_nullable
as Supervisor?,ledger: freezed == ledger ? _self.ledger : ledger // ignore: cast_nullable_to_non_nullable
as Ledger?,resolveDependencies: freezed == resolveDependencies ? _self.resolveDependencies : resolveDependencies // ignore: cast_nullable_to_non_nullable
as Future<void> Function()?,checkSdk: freezed == checkSdk ? _self.checkSdk : checkSdk // ignore: cast_nullable_to_non_nullable
as Future<List<String>> Function()?,
  ));
}
/// Create a copy of RunContext
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$BudgetsCopyWith<$Res> get budgets {
  
  return $BudgetsCopyWith<$Res>(_self.budgets, (value) {
    return _then(_self.copyWith(budgets: value));
  });
}/// Create a copy of RunContext
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LadderConfigCopyWith<$Res> get ladderConfig {
  
  return $LadderConfigCopyWith<$Res>(_self.ladderConfig, (value) {
    return _then(_self.copyWith(ladderConfig: value));
  });
}
}


/// Adds pattern-matching-related methods to [RunContext].
extension RunContextPatterns on RunContext {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _RunContext value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _RunContext() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _RunContext value)  $default,){
final _that = this;
switch (_that) {
case _RunContext():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _RunContext value)?  $default,){
final _that = this;
switch (_that) {
case _RunContext() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String topic,  int chainNumber,  bool selfHosting,  Budgets budgets,  LadderConfig ladderConfig,  String sdk,  bool retry,  String historyPath,  Log log,  DateTime started,  GateOverride? gateOverride,  TrustedRoot? root,  BoardRepositoryInterface? board,  Supervisor? supervisor,  Ledger? ledger,  Future<void> Function()? resolveDependencies,  Future<List<String>> Function()? checkSdk)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _RunContext() when $default != null:
return $default(_that.topic,_that.chainNumber,_that.selfHosting,_that.budgets,_that.ladderConfig,_that.sdk,_that.retry,_that.historyPath,_that.log,_that.started,_that.gateOverride,_that.root,_that.board,_that.supervisor,_that.ledger,_that.resolveDependencies,_that.checkSdk);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String topic,  int chainNumber,  bool selfHosting,  Budgets budgets,  LadderConfig ladderConfig,  String sdk,  bool retry,  String historyPath,  Log log,  DateTime started,  GateOverride? gateOverride,  TrustedRoot? root,  BoardRepositoryInterface? board,  Supervisor? supervisor,  Ledger? ledger,  Future<void> Function()? resolveDependencies,  Future<List<String>> Function()? checkSdk)  $default,) {final _that = this;
switch (_that) {
case _RunContext():
return $default(_that.topic,_that.chainNumber,_that.selfHosting,_that.budgets,_that.ladderConfig,_that.sdk,_that.retry,_that.historyPath,_that.log,_that.started,_that.gateOverride,_that.root,_that.board,_that.supervisor,_that.ledger,_that.resolveDependencies,_that.checkSdk);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String topic,  int chainNumber,  bool selfHosting,  Budgets budgets,  LadderConfig ladderConfig,  String sdk,  bool retry,  String historyPath,  Log log,  DateTime started,  GateOverride? gateOverride,  TrustedRoot? root,  BoardRepositoryInterface? board,  Supervisor? supervisor,  Ledger? ledger,  Future<void> Function()? resolveDependencies,  Future<List<String>> Function()? checkSdk)?  $default,) {final _that = this;
switch (_that) {
case _RunContext() when $default != null:
return $default(_that.topic,_that.chainNumber,_that.selfHosting,_that.budgets,_that.ladderConfig,_that.sdk,_that.retry,_that.historyPath,_that.log,_that.started,_that.gateOverride,_that.root,_that.board,_that.supervisor,_that.ledger,_that.resolveDependencies,_that.checkSdk);case _:
  return null;

}
}

}

/// @nodoc


class _RunContext extends RunContext {
  const _RunContext({required this.topic, required this.chainNumber, required this.selfHosting, required this.budgets, required this.ladderConfig, required this.sdk, required this.retry, required this.historyPath, required this.log, required this.started, this.gateOverride, this.root, this.board, this.supervisor, this.ledger, this.resolveDependencies, this.checkSdk}): super._();
  

@override final  String topic;
@override final  int chainNumber;
@override final  bool selfHosting;
@override final  Budgets budgets;
@override final  LadderConfig ladderConfig;
@override final  String sdk;
@override final  bool retry;
@override final  String historyPath;
@override final  Log log;
@override final  DateTime started;
@override final  GateOverride? gateOverride;
@override final  TrustedRoot? root;
@override final  BoardRepositoryInterface? board;
@override final  Supervisor? supervisor;
@override final  Ledger? ledger;
@override final  Future<void> Function()? resolveDependencies;
@override final  Future<List<String>> Function()? checkSdk;

/// Create a copy of RunContext
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$RunContextCopyWith<_RunContext> get copyWith => __$RunContextCopyWithImpl<_RunContext>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _RunContext&&(identical(other.topic, topic) || other.topic == topic)&&(identical(other.chainNumber, chainNumber) || other.chainNumber == chainNumber)&&(identical(other.selfHosting, selfHosting) || other.selfHosting == selfHosting)&&(identical(other.budgets, budgets) || other.budgets == budgets)&&(identical(other.ladderConfig, ladderConfig) || other.ladderConfig == ladderConfig)&&(identical(other.sdk, sdk) || other.sdk == sdk)&&(identical(other.retry, retry) || other.retry == retry)&&(identical(other.historyPath, historyPath) || other.historyPath == historyPath)&&(identical(other.log, log) || other.log == log)&&(identical(other.started, started) || other.started == started)&&(identical(other.gateOverride, gateOverride) || other.gateOverride == gateOverride)&&(identical(other.root, root) || other.root == root)&&(identical(other.board, board) || other.board == board)&&(identical(other.supervisor, supervisor) || other.supervisor == supervisor)&&(identical(other.ledger, ledger) || other.ledger == ledger)&&(identical(other.resolveDependencies, resolveDependencies) || other.resolveDependencies == resolveDependencies)&&(identical(other.checkSdk, checkSdk) || other.checkSdk == checkSdk));
}


@override
int get hashCode {
    return Object.hash(runtimeType,topic,chainNumber,selfHosting,budgets,ladderConfig,sdk,retry,historyPath,log,started,gateOverride,root,board,supervisor,ledger,resolveDependencies,checkSdk);
}

@override
String toString() {
    return 'RunContext(topic: $topic, chainNumber: $chainNumber, selfHosting: $selfHosting, budgets: $budgets, ladderConfig: $ladderConfig, sdk: $sdk, retry: $retry, historyPath: $historyPath, log: $log, started: $started, gateOverride: $gateOverride, root: $root, board: $board, supervisor: $supervisor, ledger: $ledger, resolveDependencies: $resolveDependencies, checkSdk: $checkSdk)';
}


}

/// @nodoc
abstract mixin class _$RunContextCopyWith<$Res> implements $RunContextCopyWith<$Res> {
  factory _$RunContextCopyWith(_RunContext value, $Res Function(_RunContext) _then) = __$RunContextCopyWithImpl;
@override @useResult
$Res call({
 String topic, int chainNumber, bool selfHosting, Budgets budgets, LadderConfig ladderConfig, String sdk, bool retry, String historyPath, Log log, DateTime started, GateOverride? gateOverride, TrustedRoot? root, BoardRepositoryInterface? board, Supervisor? supervisor, Ledger? ledger, Future<void> Function()? resolveDependencies, Future<List<String>> Function()? checkSdk
});


@override $BudgetsCopyWith<$Res> get budgets;@override $LadderConfigCopyWith<$Res> get ladderConfig;

}
/// @nodoc
class __$RunContextCopyWithImpl<$Res>
    implements _$RunContextCopyWith<$Res> {
  __$RunContextCopyWithImpl(this._self, this._then);

  final _RunContext _self;
  final $Res Function(_RunContext) _then;

/// Create a copy of RunContext
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? topic = null,Object? chainNumber = null,Object? selfHosting = null,Object? budgets = null,Object? ladderConfig = null,Object? sdk = null,Object? retry = null,Object? historyPath = null,Object? log = null,Object? started = null,Object? gateOverride = freezed,Object? root = freezed,Object? board = freezed,Object? supervisor = freezed,Object? ledger = freezed,Object? resolveDependencies = freezed,Object? checkSdk = freezed,}) {
  return _then(_RunContext(
topic: null == topic ? _self.topic : topic // ignore: cast_nullable_to_non_nullable
as String,chainNumber: null == chainNumber ? _self.chainNumber : chainNumber // ignore: cast_nullable_to_non_nullable
as int,selfHosting: null == selfHosting ? _self.selfHosting : selfHosting // ignore: cast_nullable_to_non_nullable
as bool,budgets: null == budgets ? _self.budgets : budgets // ignore: cast_nullable_to_non_nullable
as Budgets,ladderConfig: null == ladderConfig ? _self.ladderConfig : ladderConfig // ignore: cast_nullable_to_non_nullable
as LadderConfig,sdk: null == sdk ? _self.sdk : sdk // ignore: cast_nullable_to_non_nullable
as String,retry: null == retry ? _self.retry : retry // ignore: cast_nullable_to_non_nullable
as bool,historyPath: null == historyPath ? _self.historyPath : historyPath // ignore: cast_nullable_to_non_nullable
as String,log: null == log ? _self.log : log // ignore: cast_nullable_to_non_nullable
as Log,started: null == started ? _self.started : started // ignore: cast_nullable_to_non_nullable
as DateTime,gateOverride: freezed == gateOverride ? _self.gateOverride : gateOverride // ignore: cast_nullable_to_non_nullable
as GateOverride?,root: freezed == root ? _self.root : root // ignore: cast_nullable_to_non_nullable
as TrustedRoot?,board: freezed == board ? _self.board : board // ignore: cast_nullable_to_non_nullable
as BoardRepositoryInterface?,supervisor: freezed == supervisor ? _self.supervisor : supervisor // ignore: cast_nullable_to_non_nullable
as Supervisor?,ledger: freezed == ledger ? _self.ledger : ledger // ignore: cast_nullable_to_non_nullable
as Ledger?,resolveDependencies: freezed == resolveDependencies ? _self.resolveDependencies : resolveDependencies // ignore: cast_nullable_to_non_nullable
as Future<void> Function()?,checkSdk: freezed == checkSdk ? _self.checkSdk : checkSdk // ignore: cast_nullable_to_non_nullable
as Future<List<String>> Function()?,
  ));
}

/// Create a copy of RunContext
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$BudgetsCopyWith<$Res> get budgets {
  
  return $BudgetsCopyWith<$Res>(_self.budgets, (value) {
    return _then(_self.copyWith(budgets: value));
  });
}/// Create a copy of RunContext
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LadderConfigCopyWith<$Res> get ladderConfig {
  
  return $LadderConfigCopyWith<$Res>(_self.ladderConfig, (value) {
    return _then(_self.copyWith(ladderConfig: value));
  });
}
}

// dart format on
