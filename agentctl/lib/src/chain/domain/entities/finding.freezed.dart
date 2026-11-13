// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'finding.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$Finding {

 String get id; Map<String, Object?> get data; bool get refuted; String get skeptic;/// Whether its skeptic has run; the state is saved after every agent, so a
/// halt mid-review loses nothing already paid for.
 bool get challenged;/// The reviewer run it came from: the step id (spec) or `B1`… (quality). A
/// finding saved without one is challenged alone.
 String get source;/// The fixer could not fix it by the review's last rung: it stays on the PR
/// for the human reviewer, with [deferReason].
 bool get deferred; String get deferReason;/// Whether the "not fixed" reply is on the PR.
 bool get replied;
/// Create a copy of Finding
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FindingCopyWith<Finding> get copyWith => _$FindingCopyWithImpl<Finding>(this as Finding, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as Finding;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Finding&&(identical(other.id, _this.id) || other.id == _this.id)&&const DeepCollectionEquality().equals(other.data, _this.data)&&(identical(other.refuted, _this.refuted) || other.refuted == _this.refuted)&&(identical(other.skeptic, _this.skeptic) || other.skeptic == _this.skeptic)&&(identical(other.challenged, _this.challenged) || other.challenged == _this.challenged)&&(identical(other.source, _this.source) || other.source == _this.source)&&(identical(other.deferred, _this.deferred) || other.deferred == _this.deferred)&&(identical(other.deferReason, _this.deferReason) || other.deferReason == _this.deferReason)&&(identical(other.replied, _this.replied) || other.replied == _this.replied));
}


@override
int get hashCode {
  final _this = this as Finding;
  return Object.hash(runtimeType,_this.id,const DeepCollectionEquality().hash(_this.data),_this.refuted,_this.skeptic,_this.challenged,_this.source,_this.deferred,_this.deferReason,_this.replied);
}

@override
String toString() {
  final _this = this as Finding;
  return 'Finding(id: ${_this.id}, data: ${_this.data}, refuted: ${_this.refuted}, skeptic: ${_this.skeptic}, challenged: ${_this.challenged}, source: ${_this.source}, deferred: ${_this.deferred}, deferReason: ${_this.deferReason}, replied: ${_this.replied})';
}


}

/// @nodoc
abstract mixin class $FindingCopyWith<$Res>  {
  factory $FindingCopyWith(Finding value, $Res Function(Finding) _then) = _$FindingCopyWithImpl;
@useResult
$Res call({
 String id, Map<String, Object?> data, bool refuted, String skeptic, bool challenged, String source, bool deferred, String deferReason, bool replied
});




}
/// @nodoc
class _$FindingCopyWithImpl<$Res>
    implements $FindingCopyWith<$Res> {
  _$FindingCopyWithImpl(this._self, this._then);

  final Finding _self;
  final $Res Function(Finding) _then;

/// Create a copy of Finding
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? data = null,Object? refuted = null,Object? skeptic = null,Object? challenged = null,Object? source = null,Object? deferred = null,Object? deferReason = null,Object? replied = null,}) {
  return _then(Finding(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,data: null == data ? _self.data : data // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>,refuted: null == refuted ? _self.refuted : refuted // ignore: cast_nullable_to_non_nullable
as bool,skeptic: null == skeptic ? _self.skeptic : skeptic // ignore: cast_nullable_to_non_nullable
as String,challenged: null == challenged ? _self.challenged : challenged // ignore: cast_nullable_to_non_nullable
as bool,source: null == source ? _self.source : source // ignore: cast_nullable_to_non_nullable
as String,deferred: null == deferred ? _self.deferred : deferred // ignore: cast_nullable_to_non_nullable
as bool,deferReason: null == deferReason ? _self.deferReason : deferReason // ignore: cast_nullable_to_non_nullable
as String,replied: null == replied ? _self.replied : replied // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [Finding].
extension FindingPatterns on Finding {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Finding value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Finding() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Finding value)  $default,){
final _that = this;
switch (_that) {
case _Finding():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Finding value)?  $default,){
final _that = this;
switch (_that) {
case _Finding() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  Map<String, Object?> data,  bool refuted,  String skeptic,  bool challenged,  String source,  bool deferred,  String deferReason,  bool replied)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Finding() when $default != null:
return $default(_that.id,_that.data,_that.refuted,_that.skeptic,_that.challenged,_that.source,_that.deferred,_that.deferReason,_that.replied);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  Map<String, Object?> data,  bool refuted,  String skeptic,  bool challenged,  String source,  bool deferred,  String deferReason,  bool replied)  $default,) {final _that = this;
switch (_that) {
case _Finding():
return $default(_that.id,_that.data,_that.refuted,_that.skeptic,_that.challenged,_that.source,_that.deferred,_that.deferReason,_that.replied);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  Map<String, Object?> data,  bool refuted,  String skeptic,  bool challenged,  String source,  bool deferred,  String deferReason,  bool replied)?  $default,) {final _that = this;
switch (_that) {
case _Finding() when $default != null:
return $default(_that.id,_that.data,_that.refuted,_that.skeptic,_that.challenged,_that.source,_that.deferred,_that.deferReason,_that.replied);case _:
  return null;

}
}

}

/// @nodoc


class _Finding extends Finding {
  const _Finding({required this.id, required  Map<String, Object?> data, this.refuted = false, this.skeptic = '', this.challenged = false, this.source = '', this.deferred = false, this.deferReason = '', this.replied = false}): _data = data,super._();
  

@override final  String id;
 final  Map<String, Object?> _data;
@override Map<String, Object?> get data {
  if (_data is EqualUnmodifiableMapView) return _data;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_data);
}

@override@JsonKey() final  bool refuted;
@override@JsonKey() final  String skeptic;
/// Whether its skeptic has run; the state is saved after every agent, so a
/// halt mid-review loses nothing already paid for.
@override@JsonKey() final  bool challenged;
/// The reviewer run it came from: the step id (spec) or `B1`… (quality). A
/// finding saved without one is challenged alone.
@override@JsonKey() final  String source;
/// The fixer could not fix it by the review's last rung: it stays on the PR
/// for the human reviewer, with [deferReason].
@override@JsonKey() final  bool deferred;
@override@JsonKey() final  String deferReason;
/// Whether the "not fixed" reply is on the PR.
@override@JsonKey() final  bool replied;

/// Create a copy of Finding
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$FindingCopyWith<_Finding> get copyWith => __$FindingCopyWithImpl<_Finding>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Finding&&(identical(other.id, id) || other.id == id)&&const DeepCollectionEquality().equals(other.data, _data)&&(identical(other.refuted, refuted) || other.refuted == refuted)&&(identical(other.skeptic, skeptic) || other.skeptic == skeptic)&&(identical(other.challenged, challenged) || other.challenged == challenged)&&(identical(other.source, source) || other.source == source)&&(identical(other.deferred, deferred) || other.deferred == deferred)&&(identical(other.deferReason, deferReason) || other.deferReason == deferReason)&&(identical(other.replied, replied) || other.replied == replied));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,const DeepCollectionEquality().hash(_data),refuted,skeptic,challenged,source,deferred,deferReason,replied);
}

@override
String toString() {
    return 'Finding(id: $id, data: $data, refuted: $refuted, skeptic: $skeptic, challenged: $challenged, source: $source, deferred: $deferred, deferReason: $deferReason, replied: $replied)';
}


}

/// @nodoc
abstract mixin class _$FindingCopyWith<$Res> implements $FindingCopyWith<$Res> {
  factory _$FindingCopyWith(_Finding value, $Res Function(_Finding) _then) = __$FindingCopyWithImpl;
@override @useResult
$Res call({
 String id, Map<String, Object?> data, bool refuted, String skeptic, bool challenged, String source, bool deferred, String deferReason, bool replied
});




}
/// @nodoc
class __$FindingCopyWithImpl<$Res>
    implements _$FindingCopyWith<$Res> {
  __$FindingCopyWithImpl(this._self, this._then);

  final _Finding _self;
  final $Res Function(_Finding) _then;

/// Create a copy of Finding
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? data = null,Object? refuted = null,Object? skeptic = null,Object? challenged = null,Object? source = null,Object? deferred = null,Object? deferReason = null,Object? replied = null,}) {
  return _then(_Finding(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,data: null == data ? _self._data : data // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>,refuted: null == refuted ? _self.refuted : refuted // ignore: cast_nullable_to_non_nullable
as bool,skeptic: null == skeptic ? _self.skeptic : skeptic // ignore: cast_nullable_to_non_nullable
as String,challenged: null == challenged ? _self.challenged : challenged // ignore: cast_nullable_to_non_nullable
as bool,source: null == source ? _self.source : source // ignore: cast_nullable_to_non_nullable
as String,deferred: null == deferred ? _self.deferred : deferred // ignore: cast_nullable_to_non_nullable
as bool,deferReason: null == deferReason ? _self.deferReason : deferReason // ignore: cast_nullable_to_non_nullable
as String,replied: null == replied ? _self.replied : replied // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

// dart format on
