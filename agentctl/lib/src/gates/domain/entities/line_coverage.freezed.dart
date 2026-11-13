// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'line_coverage.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$LineCoverage {

 int get hit; int get executable;
/// Create a copy of LineCoverage
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LineCoverageCopyWith<LineCoverage> get copyWith => _$LineCoverageCopyWithImpl<LineCoverage>(this as LineCoverage, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as LineCoverage;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LineCoverage&&(identical(other.hit, _this.hit) || other.hit == _this.hit)&&(identical(other.executable, _this.executable) || other.executable == _this.executable));
}


@override
int get hashCode {
  final _this = this as LineCoverage;
  return Object.hash(runtimeType,_this.hit,_this.executable);
}

@override
String toString() {
  final _this = this as LineCoverage;
  return 'LineCoverage(hit: ${_this.hit}, executable: ${_this.executable})';
}


}

/// @nodoc
abstract mixin class $LineCoverageCopyWith<$Res>  {
  factory $LineCoverageCopyWith(LineCoverage value, $Res Function(LineCoverage) _then) = _$LineCoverageCopyWithImpl;
@useResult
$Res call({
 int hit, int executable
});




}
/// @nodoc
class _$LineCoverageCopyWithImpl<$Res>
    implements $LineCoverageCopyWith<$Res> {
  _$LineCoverageCopyWithImpl(this._self, this._then);

  final LineCoverage _self;
  final $Res Function(LineCoverage) _then;

/// Create a copy of LineCoverage
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? hit = null,Object? executable = null,}) {
  return _then(LineCoverage(
hit: null == hit ? _self.hit : hit // ignore: cast_nullable_to_non_nullable
as int,executable: null == executable ? _self.executable : executable // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [LineCoverage].
extension LineCoveragePatterns on LineCoverage {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LineCoverage value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LineCoverage() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LineCoverage value)  $default,){
final _that = this;
switch (_that) {
case _LineCoverage():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LineCoverage value)?  $default,){
final _that = this;
switch (_that) {
case _LineCoverage() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int hit,  int executable)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LineCoverage() when $default != null:
return $default(_that.hit,_that.executable);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int hit,  int executable)  $default,) {final _that = this;
switch (_that) {
case _LineCoverage():
return $default(_that.hit,_that.executable);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int hit,  int executable)?  $default,) {final _that = this;
switch (_that) {
case _LineCoverage() when $default != null:
return $default(_that.hit,_that.executable);case _:
  return null;

}
}

}

/// @nodoc


class _LineCoverage extends LineCoverage {
  const _LineCoverage({required this.hit, required this.executable}): super._();
  

@override final  int hit;
@override final  int executable;

/// Create a copy of LineCoverage
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LineCoverageCopyWith<_LineCoverage> get copyWith => __$LineCoverageCopyWithImpl<_LineCoverage>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _LineCoverage&&(identical(other.hit, hit) || other.hit == hit)&&(identical(other.executable, executable) || other.executable == executable));
}


@override
int get hashCode {
    return Object.hash(runtimeType,hit,executable);
}

@override
String toString() {
    return 'LineCoverage(hit: $hit, executable: $executable)';
}


}

/// @nodoc
abstract mixin class _$LineCoverageCopyWith<$Res> implements $LineCoverageCopyWith<$Res> {
  factory _$LineCoverageCopyWith(_LineCoverage value, $Res Function(_LineCoverage) _then) = __$LineCoverageCopyWithImpl;
@override @useResult
$Res call({
 int hit, int executable
});




}
/// @nodoc
class __$LineCoverageCopyWithImpl<$Res>
    implements _$LineCoverageCopyWith<$Res> {
  __$LineCoverageCopyWithImpl(this._self, this._then);

  final _LineCoverage _self;
  final $Res Function(_LineCoverage) _then;

/// Create a copy of LineCoverage
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? hit = null,Object? executable = null,}) {
  return _then(_LineCoverage(
hit: null == hit ? _self.hit : hit // ignore: cast_nullable_to_non_nullable
as int,executable: null == executable ? _self.executable : executable // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

// dart format on
