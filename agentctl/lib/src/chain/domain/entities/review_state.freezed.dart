// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'review_state.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$ReviewState {

 List<Finding> get findings; bool get posted;/// Every reviewer has returned; [reviewed] lists the steps that have.
 bool get complete; List<String> get reviewed;
/// Create a copy of ReviewState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ReviewStateCopyWith<ReviewState> get copyWith => _$ReviewStateCopyWithImpl<ReviewState>(this as ReviewState, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as ReviewState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ReviewState&&const DeepCollectionEquality().equals(other.findings, _this.findings)&&(identical(other.posted, _this.posted) || other.posted == _this.posted)&&(identical(other.complete, _this.complete) || other.complete == _this.complete)&&const DeepCollectionEquality().equals(other.reviewed, _this.reviewed));
}


@override
int get hashCode {
  final _this = this as ReviewState;
  return Object.hash(runtimeType,const DeepCollectionEquality().hash(_this.findings),_this.posted,_this.complete,const DeepCollectionEquality().hash(_this.reviewed));
}

@override
String toString() {
  final _this = this as ReviewState;
  return 'ReviewState(findings: ${_this.findings}, posted: ${_this.posted}, complete: ${_this.complete}, reviewed: ${_this.reviewed})';
}


}

/// @nodoc
abstract mixin class $ReviewStateCopyWith<$Res>  {
  factory $ReviewStateCopyWith(ReviewState value, $Res Function(ReviewState) _then) = _$ReviewStateCopyWithImpl;
@useResult
$Res call({
 List<Finding> findings, bool posted, bool complete, List<String> reviewed
});




}
/// @nodoc
class _$ReviewStateCopyWithImpl<$Res>
    implements $ReviewStateCopyWith<$Res> {
  _$ReviewStateCopyWithImpl(this._self, this._then);

  final ReviewState _self;
  final $Res Function(ReviewState) _then;

/// Create a copy of ReviewState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? findings = null,Object? posted = null,Object? complete = null,Object? reviewed = null,}) {
  return _then(ReviewState(
findings: null == findings ? _self.findings : findings // ignore: cast_nullable_to_non_nullable
as List<Finding>,posted: null == posted ? _self.posted : posted // ignore: cast_nullable_to_non_nullable
as bool,complete: null == complete ? _self.complete : complete // ignore: cast_nullable_to_non_nullable
as bool,reviewed: null == reviewed ? _self.reviewed : reviewed // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}

}


/// Adds pattern-matching-related methods to [ReviewState].
extension ReviewStatePatterns on ReviewState {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ReviewState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ReviewState() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ReviewState value)  $default,){
final _that = this;
switch (_that) {
case _ReviewState():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ReviewState value)?  $default,){
final _that = this;
switch (_that) {
case _ReviewState() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( List<Finding> findings,  bool posted,  bool complete,  List<String> reviewed)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ReviewState() when $default != null:
return $default(_that.findings,_that.posted,_that.complete,_that.reviewed);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( List<Finding> findings,  bool posted,  bool complete,  List<String> reviewed)  $default,) {final _that = this;
switch (_that) {
case _ReviewState():
return $default(_that.findings,_that.posted,_that.complete,_that.reviewed);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( List<Finding> findings,  bool posted,  bool complete,  List<String> reviewed)?  $default,) {final _that = this;
switch (_that) {
case _ReviewState() when $default != null:
return $default(_that.findings,_that.posted,_that.complete,_that.reviewed);case _:
  return null;

}
}

}

/// @nodoc


class _ReviewState extends ReviewState {
  const _ReviewState({required  List<Finding> findings, this.posted = false, this.complete = false,  List<String> reviewed = const []}): _findings = findings,_reviewed = reviewed,super._();
  

 final  List<Finding> _findings;
@override List<Finding> get findings {
  if (_findings is EqualUnmodifiableListView) return _findings;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_findings);
}

@override@JsonKey() final  bool posted;
/// Every reviewer has returned; [reviewed] lists the steps that have.
@override@JsonKey() final  bool complete;
 final  List<String> _reviewed;
@override@JsonKey() List<String> get reviewed {
  if (_reviewed is EqualUnmodifiableListView) return _reviewed;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_reviewed);
}


/// Create a copy of ReviewState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ReviewStateCopyWith<_ReviewState> get copyWith => __$ReviewStateCopyWithImpl<_ReviewState>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ReviewState&&const DeepCollectionEquality().equals(other.findings, _findings)&&(identical(other.posted, posted) || other.posted == posted)&&(identical(other.complete, complete) || other.complete == complete)&&const DeepCollectionEquality().equals(other.reviewed, _reviewed));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_findings),posted,complete,const DeepCollectionEquality().hash(_reviewed));
}

@override
String toString() {
    return 'ReviewState(findings: $findings, posted: $posted, complete: $complete, reviewed: $reviewed)';
}


}

/// @nodoc
abstract mixin class _$ReviewStateCopyWith<$Res> implements $ReviewStateCopyWith<$Res> {
  factory _$ReviewStateCopyWith(_ReviewState value, $Res Function(_ReviewState) _then) = __$ReviewStateCopyWithImpl;
@override @useResult
$Res call({
 List<Finding> findings, bool posted, bool complete, List<String> reviewed
});




}
/// @nodoc
class __$ReviewStateCopyWithImpl<$Res>
    implements _$ReviewStateCopyWith<$Res> {
  __$ReviewStateCopyWithImpl(this._self, this._then);

  final _ReviewState _self;
  final $Res Function(_ReviewState) _then;

/// Create a copy of ReviewState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? findings = null,Object? posted = null,Object? complete = null,Object? reviewed = null,}) {
  return _then(_ReviewState(
findings: null == findings ? _self._findings : findings // ignore: cast_nullable_to_non_nullable
as List<Finding>,posted: null == posted ? _self.posted : posted // ignore: cast_nullable_to_non_nullable
as bool,complete: null == complete ? _self.complete : complete // ignore: cast_nullable_to_non_nullable
as bool,reviewed: null == reviewed ? _self._reviewed : reviewed // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}


}

// dart format on
