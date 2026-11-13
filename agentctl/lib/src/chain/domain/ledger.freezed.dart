// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'ledger.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$InProgress {

 String get chain;/// The unit of work, e.g. `01-03/green`, `chain-gate`, `review/spec/S2-fix`.
 String get key; String get role; int get rung; int get attempt; String get session; String get model; String get effort;/// When the session last showed a sign of life; the prompt cache outlives
/// that by minutes only. Null in a record written before it existed.
 DateTime? get savedAt;
/// Create a copy of InProgress
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$InProgressCopyWith<InProgress> get copyWith => _$InProgressCopyWithImpl<InProgress>(this as InProgress, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as InProgress;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is InProgress&&(identical(other.chain, _this.chain) || other.chain == _this.chain)&&(identical(other.key, _this.key) || other.key == _this.key)&&(identical(other.role, _this.role) || other.role == _this.role)&&(identical(other.rung, _this.rung) || other.rung == _this.rung)&&(identical(other.attempt, _this.attempt) || other.attempt == _this.attempt)&&(identical(other.session, _this.session) || other.session == _this.session)&&(identical(other.model, _this.model) || other.model == _this.model)&&(identical(other.effort, _this.effort) || other.effort == _this.effort)&&(identical(other.savedAt, _this.savedAt) || other.savedAt == _this.savedAt));
}


@override
int get hashCode {
  final _this = this as InProgress;
  return Object.hash(runtimeType,_this.chain,_this.key,_this.role,_this.rung,_this.attempt,_this.session,_this.model,_this.effort,_this.savedAt);
}

@override
String toString() {
  final _this = this as InProgress;
  return 'InProgress(chain: ${_this.chain}, key: ${_this.key}, role: ${_this.role}, rung: ${_this.rung}, attempt: ${_this.attempt}, session: ${_this.session}, model: ${_this.model}, effort: ${_this.effort}, savedAt: ${_this.savedAt})';
}


}

/// @nodoc
abstract mixin class $InProgressCopyWith<$Res>  {
  factory $InProgressCopyWith(InProgress value, $Res Function(InProgress) _then) = _$InProgressCopyWithImpl;
@useResult
$Res call({
 String chain, String key, String role, int rung, int attempt, String session, String model, String effort, DateTime? savedAt
});




}
/// @nodoc
class _$InProgressCopyWithImpl<$Res>
    implements $InProgressCopyWith<$Res> {
  _$InProgressCopyWithImpl(this._self, this._then);

  final InProgress _self;
  final $Res Function(InProgress) _then;

/// Create a copy of InProgress
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? chain = null,Object? key = null,Object? role = null,Object? rung = null,Object? attempt = null,Object? session = null,Object? model = null,Object? effort = null,Object? savedAt = freezed,}) {
  return _then(InProgress(
chain: null == chain ? _self.chain : chain // ignore: cast_nullable_to_non_nullable
as String,key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,role: null == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as String,rung: null == rung ? _self.rung : rung // ignore: cast_nullable_to_non_nullable
as int,attempt: null == attempt ? _self.attempt : attempt // ignore: cast_nullable_to_non_nullable
as int,session: null == session ? _self.session : session // ignore: cast_nullable_to_non_nullable
as String,model: null == model ? _self.model : model // ignore: cast_nullable_to_non_nullable
as String,effort: null == effort ? _self.effort : effort // ignore: cast_nullable_to_non_nullable
as String,savedAt: freezed == savedAt ? _self.savedAt : savedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [InProgress].
extension InProgressPatterns on InProgress {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _InProgress value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _InProgress() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _InProgress value)  $default,){
final _that = this;
switch (_that) {
case _InProgress():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _InProgress value)?  $default,){
final _that = this;
switch (_that) {
case _InProgress() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String chain,  String key,  String role,  int rung,  int attempt,  String session,  String model,  String effort,  DateTime? savedAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _InProgress() when $default != null:
return $default(_that.chain,_that.key,_that.role,_that.rung,_that.attempt,_that.session,_that.model,_that.effort,_that.savedAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String chain,  String key,  String role,  int rung,  int attempt,  String session,  String model,  String effort,  DateTime? savedAt)  $default,) {final _that = this;
switch (_that) {
case _InProgress():
return $default(_that.chain,_that.key,_that.role,_that.rung,_that.attempt,_that.session,_that.model,_that.effort,_that.savedAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String chain,  String key,  String role,  int rung,  int attempt,  String session,  String model,  String effort,  DateTime? savedAt)?  $default,) {final _that = this;
switch (_that) {
case _InProgress() when $default != null:
return $default(_that.chain,_that.key,_that.role,_that.rung,_that.attempt,_that.session,_that.model,_that.effort,_that.savedAt);case _:
  return null;

}
}

}

/// @nodoc


class _InProgress extends InProgress {
  const _InProgress({required this.chain, required this.key, required this.role, required this.rung, required this.attempt, required this.session, required this.model, required this.effort, this.savedAt}): super._();
  

@override final  String chain;
/// The unit of work, e.g. `01-03/green`, `chain-gate`, `review/spec/S2-fix`.
@override final  String key;
@override final  String role;
@override final  int rung;
@override final  int attempt;
@override final  String session;
@override final  String model;
@override final  String effort;
/// When the session last showed a sign of life; the prompt cache outlives
/// that by minutes only. Null in a record written before it existed.
@override final  DateTime? savedAt;

/// Create a copy of InProgress
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$InProgressCopyWith<_InProgress> get copyWith => __$InProgressCopyWithImpl<_InProgress>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _InProgress&&(identical(other.chain, chain) || other.chain == chain)&&(identical(other.key, key) || other.key == key)&&(identical(other.role, role) || other.role == role)&&(identical(other.rung, rung) || other.rung == rung)&&(identical(other.attempt, attempt) || other.attempt == attempt)&&(identical(other.session, session) || other.session == session)&&(identical(other.model, model) || other.model == model)&&(identical(other.effort, effort) || other.effort == effort)&&(identical(other.savedAt, savedAt) || other.savedAt == savedAt));
}


@override
int get hashCode {
    return Object.hash(runtimeType,chain,key,role,rung,attempt,session,model,effort,savedAt);
}

@override
String toString() {
    return 'InProgress(chain: $chain, key: $key, role: $role, rung: $rung, attempt: $attempt, session: $session, model: $model, effort: $effort, savedAt: $savedAt)';
}


}

/// @nodoc
abstract mixin class _$InProgressCopyWith<$Res> implements $InProgressCopyWith<$Res> {
  factory _$InProgressCopyWith(_InProgress value, $Res Function(_InProgress) _then) = __$InProgressCopyWithImpl;
@override @useResult
$Res call({
 String chain, String key, String role, int rung, int attempt, String session, String model, String effort, DateTime? savedAt
});




}
/// @nodoc
class __$InProgressCopyWithImpl<$Res>
    implements _$InProgressCopyWith<$Res> {
  __$InProgressCopyWithImpl(this._self, this._then);

  final _InProgress _self;
  final $Res Function(_InProgress) _then;

/// Create a copy of InProgress
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? chain = null,Object? key = null,Object? role = null,Object? rung = null,Object? attempt = null,Object? session = null,Object? model = null,Object? effort = null,Object? savedAt = freezed,}) {
  return _then(_InProgress(
chain: null == chain ? _self.chain : chain // ignore: cast_nullable_to_non_nullable
as String,key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,role: null == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as String,rung: null == rung ? _self.rung : rung // ignore: cast_nullable_to_non_nullable
as int,attempt: null == attempt ? _self.attempt : attempt // ignore: cast_nullable_to_non_nullable
as int,session: null == session ? _self.session : session // ignore: cast_nullable_to_non_nullable
as String,model: null == model ? _self.model : model // ignore: cast_nullable_to_non_nullable
as String,effort: null == effort ? _self.effort : effort // ignore: cast_nullable_to_non_nullable
as String,savedAt: freezed == savedAt ? _self.savedAt : savedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

// dart format on
