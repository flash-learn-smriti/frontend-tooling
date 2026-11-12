// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'forbid_rule.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$ForbidRule {

 String get pattern; String get why;
/// Create a copy of ForbidRule
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ForbidRuleCopyWith<ForbidRule> get copyWith => _$ForbidRuleCopyWithImpl<ForbidRule>(this as ForbidRule, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as ForbidRule;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ForbidRule&&(identical(other.pattern, _this.pattern) || other.pattern == _this.pattern)&&(identical(other.why, _this.why) || other.why == _this.why));
}


@override
int get hashCode {
  final _this = this as ForbidRule;
  return Object.hash(runtimeType,_this.pattern,_this.why);
}

@override
String toString() {
  final _this = this as ForbidRule;
  return 'ForbidRule(pattern: ${_this.pattern}, why: ${_this.why})';
}


}

/// @nodoc
abstract mixin class $ForbidRuleCopyWith<$Res>  {
  factory $ForbidRuleCopyWith(ForbidRule value, $Res Function(ForbidRule) _then) = _$ForbidRuleCopyWithImpl;
@useResult
$Res call({
 String pattern, String why
});




}
/// @nodoc
class _$ForbidRuleCopyWithImpl<$Res>
    implements $ForbidRuleCopyWith<$Res> {
  _$ForbidRuleCopyWithImpl(this._self, this._then);

  final ForbidRule _self;
  final $Res Function(ForbidRule) _then;

/// Create a copy of ForbidRule
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? pattern = null,Object? why = null,}) {
  return _then(ForbidRule(
null == pattern ? _self.pattern : pattern // ignore: cast_nullable_to_non_nullable
as String,null == why ? _self.why : why // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [ForbidRule].
extension ForbidRulePatterns on ForbidRule {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ForbidRule value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ForbidRule() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ForbidRule value)  $default,){
final _that = this;
switch (_that) {
case _ForbidRule():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ForbidRule value)?  $default,){
final _that = this;
switch (_that) {
case _ForbidRule() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String pattern,  String why)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ForbidRule() when $default != null:
return $default(_that.pattern,_that.why);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String pattern,  String why)  $default,) {final _that = this;
switch (_that) {
case _ForbidRule():
return $default(_that.pattern,_that.why);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String pattern,  String why)?  $default,) {final _that = this;
switch (_that) {
case _ForbidRule() when $default != null:
return $default(_that.pattern,_that.why);case _:
  return null;

}
}

}

/// @nodoc


class _ForbidRule extends ForbidRule {
  const _ForbidRule(this.pattern, this.why): super._();
  

@override final  String pattern;
@override final  String why;

/// Create a copy of ForbidRule
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ForbidRuleCopyWith<_ForbidRule> get copyWith => __$ForbidRuleCopyWithImpl<_ForbidRule>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ForbidRule&&(identical(other.pattern, pattern) || other.pattern == pattern)&&(identical(other.why, why) || other.why == why));
}


@override
int get hashCode {
    return Object.hash(runtimeType,pattern,why);
}

@override
String toString() {
    return 'ForbidRule(pattern: $pattern, why: $why)';
}


}

/// @nodoc
abstract mixin class _$ForbidRuleCopyWith<$Res> implements $ForbidRuleCopyWith<$Res> {
  factory _$ForbidRuleCopyWith(_ForbidRule value, $Res Function(_ForbidRule) _then) = __$ForbidRuleCopyWithImpl;
@override @useResult
$Res call({
 String pattern, String why
});




}
/// @nodoc
class __$ForbidRuleCopyWithImpl<$Res>
    implements _$ForbidRuleCopyWith<$Res> {
  __$ForbidRuleCopyWithImpl(this._self, this._then);

  final _ForbidRule _self;
  final $Res Function(_ForbidRule) _then;

/// Create a copy of ForbidRule
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? pattern = null,Object? why = null,}) {
  return _then(_ForbidRule(
null == pattern ? _self.pattern : pattern // ignore: cast_nullable_to_non_nullable
as String,null == why ? _self.why : why // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

// dart format on
