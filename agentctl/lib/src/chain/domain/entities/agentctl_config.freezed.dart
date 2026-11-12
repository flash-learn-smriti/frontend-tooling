// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'agentctl_config.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$AgentctlConfig {

 BoardConfig get board; int get stepsPerDay;
/// Create a copy of AgentctlConfig
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AgentctlConfigCopyWith<AgentctlConfig> get copyWith => _$AgentctlConfigCopyWithImpl<AgentctlConfig>(this as AgentctlConfig, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as AgentctlConfig;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AgentctlConfig&&(identical(other.board, _this.board) || other.board == _this.board)&&(identical(other.stepsPerDay, _this.stepsPerDay) || other.stepsPerDay == _this.stepsPerDay));
}


@override
int get hashCode {
  final _this = this as AgentctlConfig;
  return Object.hash(runtimeType,_this.board,_this.stepsPerDay);
}

@override
String toString() {
  final _this = this as AgentctlConfig;
  return 'AgentctlConfig(board: ${_this.board}, stepsPerDay: ${_this.stepsPerDay})';
}


}

/// @nodoc
abstract mixin class $AgentctlConfigCopyWith<$Res>  {
  factory $AgentctlConfigCopyWith(AgentctlConfig value, $Res Function(AgentctlConfig) _then) = _$AgentctlConfigCopyWithImpl;
@useResult
$Res call({
 BoardConfig board, int stepsPerDay
});


$BoardConfigCopyWith<$Res> get board;

}
/// @nodoc
class _$AgentctlConfigCopyWithImpl<$Res>
    implements $AgentctlConfigCopyWith<$Res> {
  _$AgentctlConfigCopyWithImpl(this._self, this._then);

  final AgentctlConfig _self;
  final $Res Function(AgentctlConfig) _then;

/// Create a copy of AgentctlConfig
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? board = null,Object? stepsPerDay = null,}) {
  return _then(AgentctlConfig(
board: null == board ? _self.board : board // ignore: cast_nullable_to_non_nullable
as BoardConfig,stepsPerDay: null == stepsPerDay ? _self.stepsPerDay : stepsPerDay // ignore: cast_nullable_to_non_nullable
as int,
  ));
}
/// Create a copy of AgentctlConfig
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$BoardConfigCopyWith<$Res> get board {
  
  return $BoardConfigCopyWith<$Res>(_self.board, (value) {
    return _then(_self.copyWith(board: value));
  });
}
}


/// Adds pattern-matching-related methods to [AgentctlConfig].
extension AgentctlConfigPatterns on AgentctlConfig {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AgentctlConfig value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AgentctlConfig() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AgentctlConfig value)  $default,){
final _that = this;
switch (_that) {
case _AgentctlConfig():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AgentctlConfig value)?  $default,){
final _that = this;
switch (_that) {
case _AgentctlConfig() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( BoardConfig board,  int stepsPerDay)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AgentctlConfig() when $default != null:
return $default(_that.board,_that.stepsPerDay);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( BoardConfig board,  int stepsPerDay)  $default,) {final _that = this;
switch (_that) {
case _AgentctlConfig():
return $default(_that.board,_that.stepsPerDay);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( BoardConfig board,  int stepsPerDay)?  $default,) {final _that = this;
switch (_that) {
case _AgentctlConfig() when $default != null:
return $default(_that.board,_that.stepsPerDay);case _:
  return null;

}
}

}

/// @nodoc


class _AgentctlConfig extends AgentctlConfig {
  const _AgentctlConfig({required this.board, required this.stepsPerDay}): super._();
  

@override final  BoardConfig board;
@override final  int stepsPerDay;

/// Create a copy of AgentctlConfig
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AgentctlConfigCopyWith<_AgentctlConfig> get copyWith => __$AgentctlConfigCopyWithImpl<_AgentctlConfig>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _AgentctlConfig&&(identical(other.board, board) || other.board == board)&&(identical(other.stepsPerDay, stepsPerDay) || other.stepsPerDay == stepsPerDay));
}


@override
int get hashCode {
    return Object.hash(runtimeType,board,stepsPerDay);
}

@override
String toString() {
    return 'AgentctlConfig(board: $board, stepsPerDay: $stepsPerDay)';
}


}

/// @nodoc
abstract mixin class _$AgentctlConfigCopyWith<$Res> implements $AgentctlConfigCopyWith<$Res> {
  factory _$AgentctlConfigCopyWith(_AgentctlConfig value, $Res Function(_AgentctlConfig) _then) = __$AgentctlConfigCopyWithImpl;
@override @useResult
$Res call({
 BoardConfig board, int stepsPerDay
});


@override $BoardConfigCopyWith<$Res> get board;

}
/// @nodoc
class __$AgentctlConfigCopyWithImpl<$Res>
    implements _$AgentctlConfigCopyWith<$Res> {
  __$AgentctlConfigCopyWithImpl(this._self, this._then);

  final _AgentctlConfig _self;
  final $Res Function(_AgentctlConfig) _then;

/// Create a copy of AgentctlConfig
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? board = null,Object? stepsPerDay = null,}) {
  return _then(_AgentctlConfig(
board: null == board ? _self.board : board // ignore: cast_nullable_to_non_nullable
as BoardConfig,stepsPerDay: null == stepsPerDay ? _self.stepsPerDay : stepsPerDay // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

/// Create a copy of AgentctlConfig
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$BoardConfigCopyWith<$Res> get board {
  
  return $BoardConfigCopyWith<$Res>(_self.board, (value) {
    return _then(_self.copyWith(board: value));
  });
}
}

// dart format on
