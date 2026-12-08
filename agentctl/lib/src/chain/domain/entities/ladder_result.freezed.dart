// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'ladder_result.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$LadderResult {

 int get rung; AgentOutcome? get dispute; GateOutcome? get testFailure;
/// Create a copy of LadderResult
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LadderResultCopyWith<LadderResult> get copyWith => _$LadderResultCopyWithImpl<LadderResult>(this as LadderResult, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as LadderResult;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LadderResult&&(identical(other.rung, _this.rung) || other.rung == _this.rung)&&(identical(other.dispute, _this.dispute) || other.dispute == _this.dispute)&&(identical(other.testFailure, _this.testFailure) || other.testFailure == _this.testFailure));
}


@override
int get hashCode {
  final _this = this as LadderResult;
  return Object.hash(runtimeType,_this.rung,_this.dispute,_this.testFailure);
}

@override
String toString() {
  final _this = this as LadderResult;
  return 'LadderResult(rung: ${_this.rung}, dispute: ${_this.dispute}, testFailure: ${_this.testFailure})';
}


}

/// @nodoc
abstract mixin class $LadderResultCopyWith<$Res>  {
  factory $LadderResultCopyWith(LadderResult value, $Res Function(LadderResult) _then) = _$LadderResultCopyWithImpl;
@useResult
$Res call({
 int rung, AgentOutcome? dispute, GateOutcome? testFailure
});


$AgentOutcomeCopyWith<$Res>? get dispute;

}
/// @nodoc
class _$LadderResultCopyWithImpl<$Res>
    implements $LadderResultCopyWith<$Res> {
  _$LadderResultCopyWithImpl(this._self, this._then);

  final LadderResult _self;
  final $Res Function(LadderResult) _then;

/// Create a copy of LadderResult
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? rung = null,Object? dispute = freezed,Object? testFailure = freezed,}) {
  return _then(LadderResult(
rung: null == rung ? _self.rung : rung // ignore: cast_nullable_to_non_nullable
as int,dispute: freezed == dispute ? _self.dispute : dispute // ignore: cast_nullable_to_non_nullable
as AgentOutcome?,testFailure: freezed == testFailure ? _self.testFailure : testFailure // ignore: cast_nullable_to_non_nullable
as GateOutcome?,
  ));
}
/// Create a copy of LadderResult
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$AgentOutcomeCopyWith<$Res>? get dispute {
    if (_self.dispute == null) {
    return null;
  }

  return $AgentOutcomeCopyWith<$Res>(_self.dispute!, (value) {
    return _then(_self.copyWith(dispute: value));
  });
}
}


/// Adds pattern-matching-related methods to [LadderResult].
extension LadderResultPatterns on LadderResult {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LadderResult value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LadderResult() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LadderResult value)  $default,){
final _that = this;
switch (_that) {
case _LadderResult():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LadderResult value)?  $default,){
final _that = this;
switch (_that) {
case _LadderResult() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int rung,  AgentOutcome? dispute,  GateOutcome? testFailure)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LadderResult() when $default != null:
return $default(_that.rung,_that.dispute,_that.testFailure);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int rung,  AgentOutcome? dispute,  GateOutcome? testFailure)  $default,) {final _that = this;
switch (_that) {
case _LadderResult():
return $default(_that.rung,_that.dispute,_that.testFailure);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int rung,  AgentOutcome? dispute,  GateOutcome? testFailure)?  $default,) {final _that = this;
switch (_that) {
case _LadderResult() when $default != null:
return $default(_that.rung,_that.dispute,_that.testFailure);case _:
  return null;

}
}

}

/// @nodoc


class _LadderResult extends LadderResult {
  const _LadderResult({required this.rung, this.dispute, this.testFailure}): super._();
  

@override final  int rung;
@override final  AgentOutcome? dispute;
@override final  GateOutcome? testFailure;

/// Create a copy of LadderResult
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LadderResultCopyWith<_LadderResult> get copyWith => __$LadderResultCopyWithImpl<_LadderResult>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _LadderResult&&(identical(other.rung, rung) || other.rung == rung)&&(identical(other.dispute, dispute) || other.dispute == dispute)&&(identical(other.testFailure, testFailure) || other.testFailure == testFailure));
}


@override
int get hashCode {
    return Object.hash(runtimeType,rung,dispute,testFailure);
}

@override
String toString() {
    return 'LadderResult(rung: $rung, dispute: $dispute, testFailure: $testFailure)';
}


}

/// @nodoc
abstract mixin class _$LadderResultCopyWith<$Res> implements $LadderResultCopyWith<$Res> {
  factory _$LadderResultCopyWith(_LadderResult value, $Res Function(_LadderResult) _then) = __$LadderResultCopyWithImpl;
@override @useResult
$Res call({
 int rung, AgentOutcome? dispute, GateOutcome? testFailure
});


@override $AgentOutcomeCopyWith<$Res>? get dispute;

}
/// @nodoc
class __$LadderResultCopyWithImpl<$Res>
    implements _$LadderResultCopyWith<$Res> {
  __$LadderResultCopyWithImpl(this._self, this._then);

  final _LadderResult _self;
  final $Res Function(_LadderResult) _then;

/// Create a copy of LadderResult
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? rung = null,Object? dispute = freezed,Object? testFailure = freezed,}) {
  return _then(_LadderResult(
rung: null == rung ? _self.rung : rung // ignore: cast_nullable_to_non_nullable
as int,dispute: freezed == dispute ? _self.dispute : dispute // ignore: cast_nullable_to_non_nullable
as AgentOutcome?,testFailure: freezed == testFailure ? _self.testFailure : testFailure // ignore: cast_nullable_to_non_nullable
as GateOutcome?,
  ));
}

/// Create a copy of LadderResult
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$AgentOutcomeCopyWith<$Res>? get dispute {
    if (_self.dispute == null) {
    return null;
  }

  return $AgentOutcomeCopyWith<$Res>(_self.dispute!, (value) {
    return _then(_self.copyWith(dispute: value));
  });
}
}

// dart format on
