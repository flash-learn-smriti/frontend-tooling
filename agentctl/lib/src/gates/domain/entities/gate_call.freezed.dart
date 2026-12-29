// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'gate_call.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$GateCall {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is GateCall);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'GateCall()';
}


}

/// @nodoc
class $GateCallCopyWith<$Res>  {
$GateCallCopyWith(GateCall _, $Res Function(GateCall) __);
}


/// Adds pattern-matching-related methods to [GateCall].
extension GateCallPatterns on GateCall {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( RedCall value)?  red,TResult Function( GreenCall value)?  green,TResult Function( SnapCall value)?  snap,TResult Function( PolishCall value)?  polish,TResult Function( CheckCall value)?  check,TResult Function( ChainGateCall value)?  chainGate,TResult Function( ChainLintCall value)?  chainLint,TResult Function( ChainTestsCall value)?  chainTests,TResult Function( PlatformBuildsCall value)?  platformBuilds,TResult Function( RouteWalkCall value)?  routeWalk,TResult Function( BenchCall value)?  bench,TResult Function( QuickCall value)?  quick,TResult Function( TestsCall value)?  tests,required TResult orElse(),}){
final _that = this;
switch (_that) {
case RedCall() when red != null:
return red(_that);case GreenCall() when green != null:
return green(_that);case SnapCall() when snap != null:
return snap(_that);case PolishCall() when polish != null:
return polish(_that);case CheckCall() when check != null:
return check(_that);case ChainGateCall() when chainGate != null:
return chainGate(_that);case ChainLintCall() when chainLint != null:
return chainLint(_that);case ChainTestsCall() when chainTests != null:
return chainTests(_that);case PlatformBuildsCall() when platformBuilds != null:
return platformBuilds(_that);case RouteWalkCall() when routeWalk != null:
return routeWalk(_that);case BenchCall() when bench != null:
return bench(_that);case QuickCall() when quick != null:
return quick(_that);case TestsCall() when tests != null:
return tests(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( RedCall value)  red,required TResult Function( GreenCall value)  green,required TResult Function( SnapCall value)  snap,required TResult Function( PolishCall value)  polish,required TResult Function( CheckCall value)  check,required TResult Function( ChainGateCall value)  chainGate,required TResult Function( ChainLintCall value)  chainLint,required TResult Function( ChainTestsCall value)  chainTests,required TResult Function( PlatformBuildsCall value)  platformBuilds,required TResult Function( RouteWalkCall value)  routeWalk,required TResult Function( BenchCall value)  bench,required TResult Function( QuickCall value)  quick,required TResult Function( TestsCall value)  tests,}){
final _that = this;
switch (_that) {
case RedCall():
return red(_that);case GreenCall():
return green(_that);case SnapCall():
return snap(_that);case PolishCall():
return polish(_that);case CheckCall():
return check(_that);case ChainGateCall():
return chainGate(_that);case ChainLintCall():
return chainLint(_that);case ChainTestsCall():
return chainTests(_that);case PlatformBuildsCall():
return platformBuilds(_that);case RouteWalkCall():
return routeWalk(_that);case BenchCall():
return bench(_that);case QuickCall():
return quick(_that);case TestsCall():
return tests(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( RedCall value)?  red,TResult? Function( GreenCall value)?  green,TResult? Function( SnapCall value)?  snap,TResult? Function( PolishCall value)?  polish,TResult? Function( CheckCall value)?  check,TResult? Function( ChainGateCall value)?  chainGate,TResult? Function( ChainLintCall value)?  chainLint,TResult? Function( ChainTestsCall value)?  chainTests,TResult? Function( PlatformBuildsCall value)?  platformBuilds,TResult? Function( RouteWalkCall value)?  routeWalk,TResult? Function( BenchCall value)?  bench,TResult? Function( QuickCall value)?  quick,TResult? Function( TestsCall value)?  tests,}){
final _that = this;
switch (_that) {
case RedCall() when red != null:
return red(_that);case GreenCall() when green != null:
return green(_that);case SnapCall() when snap != null:
return snap(_that);case PolishCall() when polish != null:
return polish(_that);case CheckCall() when check != null:
return check(_that);case ChainGateCall() when chainGate != null:
return chainGate(_that);case ChainLintCall() when chainLint != null:
return chainLint(_that);case ChainTestsCall() when chainTests != null:
return chainTests(_that);case PlatformBuildsCall() when platformBuilds != null:
return platformBuilds(_that);case RouteWalkCall() when routeWalk != null:
return routeWalk(_that);case BenchCall() when bench != null:
return bench(_that);case QuickCall() when quick != null:
return quick(_that);case TestsCall() when tests != null:
return tests(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( String topic,  String step,  bool fix)?  red,TResult Function( String topic,  String step,  String? config)?  green,TResult Function( String topic,  String step)?  snap,TResult Function( String topic,  String step,  bool verify,  bool thenVerify)?  polish,TResult Function( String topic,  String step,  String? config)?  check,TResult Function( String topic,  String tag,  String base)?  chainGate,TResult Function( String topic,  String tag,  String base)?  chainLint,TResult Function( String topic,  String tag,  String base)?  chainTests,TResult Function( String topic,  String tag)?  platformBuilds,TResult Function( String topic,  String tag)?  routeWalk,TResult Function( String topic)?  bench,TResult Function( String topic,  String since,  String? requireNewTest,  String? allowRemoved)?  quick,TResult Function( List<String> files)?  tests,required TResult orElse(),}) {final _that = this;
switch (_that) {
case RedCall() when red != null:
return red(_that.topic,_that.step,_that.fix);case GreenCall() when green != null:
return green(_that.topic,_that.step,_that.config);case SnapCall() when snap != null:
return snap(_that.topic,_that.step);case PolishCall() when polish != null:
return polish(_that.topic,_that.step,_that.verify,_that.thenVerify);case CheckCall() when check != null:
return check(_that.topic,_that.step,_that.config);case ChainGateCall() when chainGate != null:
return chainGate(_that.topic,_that.tag,_that.base);case ChainLintCall() when chainLint != null:
return chainLint(_that.topic,_that.tag,_that.base);case ChainTestsCall() when chainTests != null:
return chainTests(_that.topic,_that.tag,_that.base);case PlatformBuildsCall() when platformBuilds != null:
return platformBuilds(_that.topic,_that.tag);case RouteWalkCall() when routeWalk != null:
return routeWalk(_that.topic,_that.tag);case BenchCall() when bench != null:
return bench(_that.topic);case QuickCall() when quick != null:
return quick(_that.topic,_that.since,_that.requireNewTest,_that.allowRemoved);case TestsCall() when tests != null:
return tests(_that.files);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( String topic,  String step,  bool fix)  red,required TResult Function( String topic,  String step,  String? config)  green,required TResult Function( String topic,  String step)  snap,required TResult Function( String topic,  String step,  bool verify,  bool thenVerify)  polish,required TResult Function( String topic,  String step,  String? config)  check,required TResult Function( String topic,  String tag,  String base)  chainGate,required TResult Function( String topic,  String tag,  String base)  chainLint,required TResult Function( String topic,  String tag,  String base)  chainTests,required TResult Function( String topic,  String tag)  platformBuilds,required TResult Function( String topic,  String tag)  routeWalk,required TResult Function( String topic)  bench,required TResult Function( String topic,  String since,  String? requireNewTest,  String? allowRemoved)  quick,required TResult Function( List<String> files)  tests,}) {final _that = this;
switch (_that) {
case RedCall():
return red(_that.topic,_that.step,_that.fix);case GreenCall():
return green(_that.topic,_that.step,_that.config);case SnapCall():
return snap(_that.topic,_that.step);case PolishCall():
return polish(_that.topic,_that.step,_that.verify,_that.thenVerify);case CheckCall():
return check(_that.topic,_that.step,_that.config);case ChainGateCall():
return chainGate(_that.topic,_that.tag,_that.base);case ChainLintCall():
return chainLint(_that.topic,_that.tag,_that.base);case ChainTestsCall():
return chainTests(_that.topic,_that.tag,_that.base);case PlatformBuildsCall():
return platformBuilds(_that.topic,_that.tag);case RouteWalkCall():
return routeWalk(_that.topic,_that.tag);case BenchCall():
return bench(_that.topic);case QuickCall():
return quick(_that.topic,_that.since,_that.requireNewTest,_that.allowRemoved);case TestsCall():
return tests(_that.files);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( String topic,  String step,  bool fix)?  red,TResult? Function( String topic,  String step,  String? config)?  green,TResult? Function( String topic,  String step)?  snap,TResult? Function( String topic,  String step,  bool verify,  bool thenVerify)?  polish,TResult? Function( String topic,  String step,  String? config)?  check,TResult? Function( String topic,  String tag,  String base)?  chainGate,TResult? Function( String topic,  String tag,  String base)?  chainLint,TResult? Function( String topic,  String tag,  String base)?  chainTests,TResult? Function( String topic,  String tag)?  platformBuilds,TResult? Function( String topic,  String tag)?  routeWalk,TResult? Function( String topic)?  bench,TResult? Function( String topic,  String since,  String? requireNewTest,  String? allowRemoved)?  quick,TResult? Function( List<String> files)?  tests,}) {final _that = this;
switch (_that) {
case RedCall() when red != null:
return red(_that.topic,_that.step,_that.fix);case GreenCall() when green != null:
return green(_that.topic,_that.step,_that.config);case SnapCall() when snap != null:
return snap(_that.topic,_that.step);case PolishCall() when polish != null:
return polish(_that.topic,_that.step,_that.verify,_that.thenVerify);case CheckCall() when check != null:
return check(_that.topic,_that.step,_that.config);case ChainGateCall() when chainGate != null:
return chainGate(_that.topic,_that.tag,_that.base);case ChainLintCall() when chainLint != null:
return chainLint(_that.topic,_that.tag,_that.base);case ChainTestsCall() when chainTests != null:
return chainTests(_that.topic,_that.tag,_that.base);case PlatformBuildsCall() when platformBuilds != null:
return platformBuilds(_that.topic,_that.tag);case RouteWalkCall() when routeWalk != null:
return routeWalk(_that.topic,_that.tag);case BenchCall() when bench != null:
return bench(_that.topic);case QuickCall() when quick != null:
return quick(_that.topic,_that.since,_that.requireNewTest,_that.allowRemoved);case TestsCall() when tests != null:
return tests(_that.files);case _:
  return null;

}
}

}

/// @nodoc


class RedCall extends GateCall {
  const RedCall(this.topic, this.step, {this.fix = false}): super._();
  

 final  String topic;
 final  String step;
@JsonKey() final  bool fix;

/// Create a copy of GateCall
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RedCallCopyWith<RedCall> get copyWith => _$RedCallCopyWithImpl<RedCall>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is RedCall&&(identical(other.topic, topic) || other.topic == topic)&&(identical(other.step, step) || other.step == step)&&(identical(other.fix, fix) || other.fix == fix));
}


@override
int get hashCode {
    return Object.hash(runtimeType,topic,step,fix);
}

@override
String toString() {
    return 'GateCall.red(topic: $topic, step: $step, fix: $fix)';
}


}

/// @nodoc
abstract mixin class $RedCallCopyWith<$Res> implements $GateCallCopyWith<$Res> {
  factory $RedCallCopyWith(RedCall value, $Res Function(RedCall) _then) = _$RedCallCopyWithImpl;
@useResult
$Res call({
 String topic, String step, bool fix
});




}
/// @nodoc
class _$RedCallCopyWithImpl<$Res>
    implements $RedCallCopyWith<$Res> {
  _$RedCallCopyWithImpl(this._self, this._then);

  final RedCall _self;
  final $Res Function(RedCall) _then;

/// Create a copy of GateCall
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? topic = null,Object? step = null,Object? fix = null,}) {
  return _then(RedCall(
null == topic ? _self.topic : topic // ignore: cast_nullable_to_non_nullable
as String,null == step ? _self.step : step // ignore: cast_nullable_to_non_nullable
as String,fix: null == fix ? _self.fix : fix // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc


class GreenCall extends GateCall {
  const GreenCall(this.topic, this.step, {this.config}): super._();
  

 final  String topic;
 final  String step;
 final  String? config;

/// Create a copy of GateCall
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$GreenCallCopyWith<GreenCall> get copyWith => _$GreenCallCopyWithImpl<GreenCall>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is GreenCall&&(identical(other.topic, topic) || other.topic == topic)&&(identical(other.step, step) || other.step == step)&&(identical(other.config, config) || other.config == config));
}


@override
int get hashCode {
    return Object.hash(runtimeType,topic,step,config);
}

@override
String toString() {
    return 'GateCall.green(topic: $topic, step: $step, config: $config)';
}


}

/// @nodoc
abstract mixin class $GreenCallCopyWith<$Res> implements $GateCallCopyWith<$Res> {
  factory $GreenCallCopyWith(GreenCall value, $Res Function(GreenCall) _then) = _$GreenCallCopyWithImpl;
@useResult
$Res call({
 String topic, String step, String? config
});




}
/// @nodoc
class _$GreenCallCopyWithImpl<$Res>
    implements $GreenCallCopyWith<$Res> {
  _$GreenCallCopyWithImpl(this._self, this._then);

  final GreenCall _self;
  final $Res Function(GreenCall) _then;

/// Create a copy of GateCall
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? topic = null,Object? step = null,Object? config = freezed,}) {
  return _then(GreenCall(
null == topic ? _self.topic : topic // ignore: cast_nullable_to_non_nullable
as String,null == step ? _self.step : step // ignore: cast_nullable_to_non_nullable
as String,config: freezed == config ? _self.config : config // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

/// @nodoc


class SnapCall extends GateCall {
  const SnapCall(this.topic, this.step): super._();
  

 final  String topic;
 final  String step;

/// Create a copy of GateCall
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SnapCallCopyWith<SnapCall> get copyWith => _$SnapCallCopyWithImpl<SnapCall>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is SnapCall&&(identical(other.topic, topic) || other.topic == topic)&&(identical(other.step, step) || other.step == step));
}


@override
int get hashCode {
    return Object.hash(runtimeType,topic,step);
}

@override
String toString() {
    return 'GateCall.snap(topic: $topic, step: $step)';
}


}

/// @nodoc
abstract mixin class $SnapCallCopyWith<$Res> implements $GateCallCopyWith<$Res> {
  factory $SnapCallCopyWith(SnapCall value, $Res Function(SnapCall) _then) = _$SnapCallCopyWithImpl;
@useResult
$Res call({
 String topic, String step
});




}
/// @nodoc
class _$SnapCallCopyWithImpl<$Res>
    implements $SnapCallCopyWith<$Res> {
  _$SnapCallCopyWithImpl(this._self, this._then);

  final SnapCall _self;
  final $Res Function(SnapCall) _then;

/// Create a copy of GateCall
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? topic = null,Object? step = null,}) {
  return _then(SnapCall(
null == topic ? _self.topic : topic // ignore: cast_nullable_to_non_nullable
as String,null == step ? _self.step : step // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class PolishCall extends GateCall {
  const PolishCall(this.topic, this.step, {this.verify = false, this.thenVerify = false}): super._();
  

 final  String topic;
 final  String step;
@JsonKey() final  bool verify;
@JsonKey() final  bool thenVerify;

/// Create a copy of GateCall
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PolishCallCopyWith<PolishCall> get copyWith => _$PolishCallCopyWithImpl<PolishCall>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PolishCall&&(identical(other.topic, topic) || other.topic == topic)&&(identical(other.step, step) || other.step == step)&&(identical(other.verify, verify) || other.verify == verify)&&(identical(other.thenVerify, thenVerify) || other.thenVerify == thenVerify));
}


@override
int get hashCode {
    return Object.hash(runtimeType,topic,step,verify,thenVerify);
}

@override
String toString() {
    return 'GateCall.polish(topic: $topic, step: $step, verify: $verify, thenVerify: $thenVerify)';
}


}

/// @nodoc
abstract mixin class $PolishCallCopyWith<$Res> implements $GateCallCopyWith<$Res> {
  factory $PolishCallCopyWith(PolishCall value, $Res Function(PolishCall) _then) = _$PolishCallCopyWithImpl;
@useResult
$Res call({
 String topic, String step, bool verify, bool thenVerify
});




}
/// @nodoc
class _$PolishCallCopyWithImpl<$Res>
    implements $PolishCallCopyWith<$Res> {
  _$PolishCallCopyWithImpl(this._self, this._then);

  final PolishCall _self;
  final $Res Function(PolishCall) _then;

/// Create a copy of GateCall
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? topic = null,Object? step = null,Object? verify = null,Object? thenVerify = null,}) {
  return _then(PolishCall(
null == topic ? _self.topic : topic // ignore: cast_nullable_to_non_nullable
as String,null == step ? _self.step : step // ignore: cast_nullable_to_non_nullable
as String,verify: null == verify ? _self.verify : verify // ignore: cast_nullable_to_non_nullable
as bool,thenVerify: null == thenVerify ? _self.thenVerify : thenVerify // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc


class CheckCall extends GateCall {
  const CheckCall(this.topic, this.step, {this.config}): super._();
  

 final  String topic;
 final  String step;
 final  String? config;

/// Create a copy of GateCall
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CheckCallCopyWith<CheckCall> get copyWith => _$CheckCallCopyWithImpl<CheckCall>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is CheckCall&&(identical(other.topic, topic) || other.topic == topic)&&(identical(other.step, step) || other.step == step)&&(identical(other.config, config) || other.config == config));
}


@override
int get hashCode {
    return Object.hash(runtimeType,topic,step,config);
}

@override
String toString() {
    return 'GateCall.check(topic: $topic, step: $step, config: $config)';
}


}

/// @nodoc
abstract mixin class $CheckCallCopyWith<$Res> implements $GateCallCopyWith<$Res> {
  factory $CheckCallCopyWith(CheckCall value, $Res Function(CheckCall) _then) = _$CheckCallCopyWithImpl;
@useResult
$Res call({
 String topic, String step, String? config
});




}
/// @nodoc
class _$CheckCallCopyWithImpl<$Res>
    implements $CheckCallCopyWith<$Res> {
  _$CheckCallCopyWithImpl(this._self, this._then);

  final CheckCall _self;
  final $Res Function(CheckCall) _then;

/// Create a copy of GateCall
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? topic = null,Object? step = null,Object? config = freezed,}) {
  return _then(CheckCall(
null == topic ? _self.topic : topic // ignore: cast_nullable_to_non_nullable
as String,null == step ? _self.step : step // ignore: cast_nullable_to_non_nullable
as String,config: freezed == config ? _self.config : config // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

/// @nodoc


class ChainGateCall extends GateCall {
  const ChainGateCall(this.topic, this.tag, {required this.base}): super._();
  

 final  String topic;
 final  String tag;
 final  String base;

/// Create a copy of GateCall
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ChainGateCallCopyWith<ChainGateCall> get copyWith => _$ChainGateCallCopyWithImpl<ChainGateCall>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ChainGateCall&&(identical(other.topic, topic) || other.topic == topic)&&(identical(other.tag, tag) || other.tag == tag)&&(identical(other.base, base) || other.base == base));
}


@override
int get hashCode {
    return Object.hash(runtimeType,topic,tag,base);
}

@override
String toString() {
    return 'GateCall.chainGate(topic: $topic, tag: $tag, base: $base)';
}


}

/// @nodoc
abstract mixin class $ChainGateCallCopyWith<$Res> implements $GateCallCopyWith<$Res> {
  factory $ChainGateCallCopyWith(ChainGateCall value, $Res Function(ChainGateCall) _then) = _$ChainGateCallCopyWithImpl;
@useResult
$Res call({
 String topic, String tag, String base
});




}
/// @nodoc
class _$ChainGateCallCopyWithImpl<$Res>
    implements $ChainGateCallCopyWith<$Res> {
  _$ChainGateCallCopyWithImpl(this._self, this._then);

  final ChainGateCall _self;
  final $Res Function(ChainGateCall) _then;

/// Create a copy of GateCall
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? topic = null,Object? tag = null,Object? base = null,}) {
  return _then(ChainGateCall(
null == topic ? _self.topic : topic // ignore: cast_nullable_to_non_nullable
as String,null == tag ? _self.tag : tag // ignore: cast_nullable_to_non_nullable
as String,base: null == base ? _self.base : base // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class ChainLintCall extends GateCall {
  const ChainLintCall(this.topic, this.tag, {required this.base}): super._();
  

 final  String topic;
 final  String tag;
 final  String base;

/// Create a copy of GateCall
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ChainLintCallCopyWith<ChainLintCall> get copyWith => _$ChainLintCallCopyWithImpl<ChainLintCall>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ChainLintCall&&(identical(other.topic, topic) || other.topic == topic)&&(identical(other.tag, tag) || other.tag == tag)&&(identical(other.base, base) || other.base == base));
}


@override
int get hashCode {
    return Object.hash(runtimeType,topic,tag,base);
}

@override
String toString() {
    return 'GateCall.chainLint(topic: $topic, tag: $tag, base: $base)';
}


}

/// @nodoc
abstract mixin class $ChainLintCallCopyWith<$Res> implements $GateCallCopyWith<$Res> {
  factory $ChainLintCallCopyWith(ChainLintCall value, $Res Function(ChainLintCall) _then) = _$ChainLintCallCopyWithImpl;
@useResult
$Res call({
 String topic, String tag, String base
});




}
/// @nodoc
class _$ChainLintCallCopyWithImpl<$Res>
    implements $ChainLintCallCopyWith<$Res> {
  _$ChainLintCallCopyWithImpl(this._self, this._then);

  final ChainLintCall _self;
  final $Res Function(ChainLintCall) _then;

/// Create a copy of GateCall
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? topic = null,Object? tag = null,Object? base = null,}) {
  return _then(ChainLintCall(
null == topic ? _self.topic : topic // ignore: cast_nullable_to_non_nullable
as String,null == tag ? _self.tag : tag // ignore: cast_nullable_to_non_nullable
as String,base: null == base ? _self.base : base // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class ChainTestsCall extends GateCall {
  const ChainTestsCall(this.topic, this.tag, {required this.base}): super._();
  

 final  String topic;
 final  String tag;
 final  String base;

/// Create a copy of GateCall
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ChainTestsCallCopyWith<ChainTestsCall> get copyWith => _$ChainTestsCallCopyWithImpl<ChainTestsCall>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ChainTestsCall&&(identical(other.topic, topic) || other.topic == topic)&&(identical(other.tag, tag) || other.tag == tag)&&(identical(other.base, base) || other.base == base));
}


@override
int get hashCode {
    return Object.hash(runtimeType,topic,tag,base);
}

@override
String toString() {
    return 'GateCall.chainTests(topic: $topic, tag: $tag, base: $base)';
}


}

/// @nodoc
abstract mixin class $ChainTestsCallCopyWith<$Res> implements $GateCallCopyWith<$Res> {
  factory $ChainTestsCallCopyWith(ChainTestsCall value, $Res Function(ChainTestsCall) _then) = _$ChainTestsCallCopyWithImpl;
@useResult
$Res call({
 String topic, String tag, String base
});




}
/// @nodoc
class _$ChainTestsCallCopyWithImpl<$Res>
    implements $ChainTestsCallCopyWith<$Res> {
  _$ChainTestsCallCopyWithImpl(this._self, this._then);

  final ChainTestsCall _self;
  final $Res Function(ChainTestsCall) _then;

/// Create a copy of GateCall
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? topic = null,Object? tag = null,Object? base = null,}) {
  return _then(ChainTestsCall(
null == topic ? _self.topic : topic // ignore: cast_nullable_to_non_nullable
as String,null == tag ? _self.tag : tag // ignore: cast_nullable_to_non_nullable
as String,base: null == base ? _self.base : base // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class PlatformBuildsCall extends GateCall {
  const PlatformBuildsCall(this.topic, this.tag): super._();
  

 final  String topic;
 final  String tag;

/// Create a copy of GateCall
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PlatformBuildsCallCopyWith<PlatformBuildsCall> get copyWith => _$PlatformBuildsCallCopyWithImpl<PlatformBuildsCall>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PlatformBuildsCall&&(identical(other.topic, topic) || other.topic == topic)&&(identical(other.tag, tag) || other.tag == tag));
}


@override
int get hashCode {
    return Object.hash(runtimeType,topic,tag);
}

@override
String toString() {
    return 'GateCall.platformBuilds(topic: $topic, tag: $tag)';
}


}

/// @nodoc
abstract mixin class $PlatformBuildsCallCopyWith<$Res> implements $GateCallCopyWith<$Res> {
  factory $PlatformBuildsCallCopyWith(PlatformBuildsCall value, $Res Function(PlatformBuildsCall) _then) = _$PlatformBuildsCallCopyWithImpl;
@useResult
$Res call({
 String topic, String tag
});




}
/// @nodoc
class _$PlatformBuildsCallCopyWithImpl<$Res>
    implements $PlatformBuildsCallCopyWith<$Res> {
  _$PlatformBuildsCallCopyWithImpl(this._self, this._then);

  final PlatformBuildsCall _self;
  final $Res Function(PlatformBuildsCall) _then;

/// Create a copy of GateCall
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? topic = null,Object? tag = null,}) {
  return _then(PlatformBuildsCall(
null == topic ? _self.topic : topic // ignore: cast_nullable_to_non_nullable
as String,null == tag ? _self.tag : tag // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class RouteWalkCall extends GateCall {
  const RouteWalkCall(this.topic, this.tag): super._();
  

 final  String topic;
 final  String tag;

/// Create a copy of GateCall
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RouteWalkCallCopyWith<RouteWalkCall> get copyWith => _$RouteWalkCallCopyWithImpl<RouteWalkCall>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is RouteWalkCall&&(identical(other.topic, topic) || other.topic == topic)&&(identical(other.tag, tag) || other.tag == tag));
}


@override
int get hashCode {
    return Object.hash(runtimeType,topic,tag);
}

@override
String toString() {
    return 'GateCall.routeWalk(topic: $topic, tag: $tag)';
}


}

/// @nodoc
abstract mixin class $RouteWalkCallCopyWith<$Res> implements $GateCallCopyWith<$Res> {
  factory $RouteWalkCallCopyWith(RouteWalkCall value, $Res Function(RouteWalkCall) _then) = _$RouteWalkCallCopyWithImpl;
@useResult
$Res call({
 String topic, String tag
});




}
/// @nodoc
class _$RouteWalkCallCopyWithImpl<$Res>
    implements $RouteWalkCallCopyWith<$Res> {
  _$RouteWalkCallCopyWithImpl(this._self, this._then);

  final RouteWalkCall _self;
  final $Res Function(RouteWalkCall) _then;

/// Create a copy of GateCall
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? topic = null,Object? tag = null,}) {
  return _then(RouteWalkCall(
null == topic ? _self.topic : topic // ignore: cast_nullable_to_non_nullable
as String,null == tag ? _self.tag : tag // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class BenchCall extends GateCall {
  const BenchCall(this.topic): super._();
  

 final  String topic;

/// Create a copy of GateCall
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BenchCallCopyWith<BenchCall> get copyWith => _$BenchCallCopyWithImpl<BenchCall>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is BenchCall&&(identical(other.topic, topic) || other.topic == topic));
}


@override
int get hashCode {
    return Object.hash(runtimeType,topic);
}

@override
String toString() {
    return 'GateCall.bench(topic: $topic)';
}


}

/// @nodoc
abstract mixin class $BenchCallCopyWith<$Res> implements $GateCallCopyWith<$Res> {
  factory $BenchCallCopyWith(BenchCall value, $Res Function(BenchCall) _then) = _$BenchCallCopyWithImpl;
@useResult
$Res call({
 String topic
});




}
/// @nodoc
class _$BenchCallCopyWithImpl<$Res>
    implements $BenchCallCopyWith<$Res> {
  _$BenchCallCopyWithImpl(this._self, this._then);

  final BenchCall _self;
  final $Res Function(BenchCall) _then;

/// Create a copy of GateCall
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? topic = null,}) {
  return _then(BenchCall(
null == topic ? _self.topic : topic // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class QuickCall extends GateCall {
  const QuickCall(this.topic, {required this.since, this.requireNewTest, this.allowRemoved}): super._();
  

 final  String topic;
 final  String since;
 final  String? requireNewTest;
 final  String? allowRemoved;

/// Create a copy of GateCall
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$QuickCallCopyWith<QuickCall> get copyWith => _$QuickCallCopyWithImpl<QuickCall>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is QuickCall&&(identical(other.topic, topic) || other.topic == topic)&&(identical(other.since, since) || other.since == since)&&(identical(other.requireNewTest, requireNewTest) || other.requireNewTest == requireNewTest)&&(identical(other.allowRemoved, allowRemoved) || other.allowRemoved == allowRemoved));
}


@override
int get hashCode {
    return Object.hash(runtimeType,topic,since,requireNewTest,allowRemoved);
}

@override
String toString() {
    return 'GateCall.quick(topic: $topic, since: $since, requireNewTest: $requireNewTest, allowRemoved: $allowRemoved)';
}


}

/// @nodoc
abstract mixin class $QuickCallCopyWith<$Res> implements $GateCallCopyWith<$Res> {
  factory $QuickCallCopyWith(QuickCall value, $Res Function(QuickCall) _then) = _$QuickCallCopyWithImpl;
@useResult
$Res call({
 String topic, String since, String? requireNewTest, String? allowRemoved
});




}
/// @nodoc
class _$QuickCallCopyWithImpl<$Res>
    implements $QuickCallCopyWith<$Res> {
  _$QuickCallCopyWithImpl(this._self, this._then);

  final QuickCall _self;
  final $Res Function(QuickCall) _then;

/// Create a copy of GateCall
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? topic = null,Object? since = null,Object? requireNewTest = freezed,Object? allowRemoved = freezed,}) {
  return _then(QuickCall(
null == topic ? _self.topic : topic // ignore: cast_nullable_to_non_nullable
as String,since: null == since ? _self.since : since // ignore: cast_nullable_to_non_nullable
as String,requireNewTest: freezed == requireNewTest ? _self.requireNewTest : requireNewTest // ignore: cast_nullable_to_non_nullable
as String?,allowRemoved: freezed == allowRemoved ? _self.allowRemoved : allowRemoved // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

/// @nodoc


class TestsCall extends GateCall {
  const TestsCall( List<String> files): _files = files,super._();
  

 final  List<String> _files;
 List<String> get files {
  if (_files is EqualUnmodifiableListView) return _files;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_files);
}


/// Create a copy of GateCall
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$TestsCallCopyWith<TestsCall> get copyWith => _$TestsCallCopyWithImpl<TestsCall>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is TestsCall&&const DeepCollectionEquality().equals(other.files, _files));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_files));
}

@override
String toString() {
    return 'GateCall.tests(files: $files)';
}


}

/// @nodoc
abstract mixin class $TestsCallCopyWith<$Res> implements $GateCallCopyWith<$Res> {
  factory $TestsCallCopyWith(TestsCall value, $Res Function(TestsCall) _then) = _$TestsCallCopyWithImpl;
@useResult
$Res call({
 List<String> files
});




}
/// @nodoc
class _$TestsCallCopyWithImpl<$Res>
    implements $TestsCallCopyWith<$Res> {
  _$TestsCallCopyWithImpl(this._self, this._then);

  final TestsCall _self;
  final $Res Function(TestsCall) _then;

/// Create a copy of GateCall
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? files = null,}) {
  return _then(TestsCall(
null == files ? _self._files : files // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}


}

// dart format on
