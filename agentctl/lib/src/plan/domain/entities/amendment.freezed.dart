// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'amendment.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$Amendment {

 String get summary; Map<String, String> get edits;
/// Create a copy of Amendment
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AmendmentCopyWith<Amendment> get copyWith => _$AmendmentCopyWithImpl<Amendment>(this as Amendment, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as Amendment;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Amendment&&(identical(other.summary, _this.summary) || other.summary == _this.summary)&&const DeepCollectionEquality().equals(other.edits, _this.edits));
}


@override
int get hashCode {
  final _this = this as Amendment;
  return Object.hash(runtimeType,_this.summary,const DeepCollectionEquality().hash(_this.edits));
}

@override
String toString() {
  final _this = this as Amendment;
  return 'Amendment(summary: ${_this.summary}, edits: ${_this.edits})';
}


}

/// @nodoc
abstract mixin class $AmendmentCopyWith<$Res>  {
  factory $AmendmentCopyWith(Amendment value, $Res Function(Amendment) _then) = _$AmendmentCopyWithImpl;
@useResult
$Res call({
 String summary, Map<String, String> edits
});




}
/// @nodoc
class _$AmendmentCopyWithImpl<$Res>
    implements $AmendmentCopyWith<$Res> {
  _$AmendmentCopyWithImpl(this._self, this._then);

  final Amendment _self;
  final $Res Function(Amendment) _then;

/// Create a copy of Amendment
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? summary = null,Object? edits = null,}) {
  return _then(Amendment(
summary: null == summary ? _self.summary : summary // ignore: cast_nullable_to_non_nullable
as String,edits: null == edits ? _self.edits : edits // ignore: cast_nullable_to_non_nullable
as Map<String, String>,
  ));
}

}


/// Adds pattern-matching-related methods to [Amendment].
extension AmendmentPatterns on Amendment {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Amendment value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Amendment() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Amendment value)  $default,){
final _that = this;
switch (_that) {
case _Amendment():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Amendment value)?  $default,){
final _that = this;
switch (_that) {
case _Amendment() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String summary,  Map<String, String> edits)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Amendment() when $default != null:
return $default(_that.summary,_that.edits);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String summary,  Map<String, String> edits)  $default,) {final _that = this;
switch (_that) {
case _Amendment():
return $default(_that.summary,_that.edits);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String summary,  Map<String, String> edits)?  $default,) {final _that = this;
switch (_that) {
case _Amendment() when $default != null:
return $default(_that.summary,_that.edits);case _:
  return null;

}
}

}

/// @nodoc


class _Amendment implements Amendment {
  const _Amendment({required this.summary, required  Map<String, String> edits}): _edits = edits;
  

@override final  String summary;
 final  Map<String, String> _edits;
@override Map<String, String> get edits {
  if (_edits is EqualUnmodifiableMapView) return _edits;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_edits);
}


/// Create a copy of Amendment
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AmendmentCopyWith<_Amendment> get copyWith => __$AmendmentCopyWithImpl<_Amendment>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Amendment&&(identical(other.summary, summary) || other.summary == summary)&&const DeepCollectionEquality().equals(other.edits, _edits));
}


@override
int get hashCode {
    return Object.hash(runtimeType,summary,const DeepCollectionEquality().hash(_edits));
}

@override
String toString() {
    return 'Amendment(summary: $summary, edits: $edits)';
}


}

/// @nodoc
abstract mixin class _$AmendmentCopyWith<$Res> implements $AmendmentCopyWith<$Res> {
  factory _$AmendmentCopyWith(_Amendment value, $Res Function(_Amendment) _then) = __$AmendmentCopyWithImpl;
@override @useResult
$Res call({
 String summary, Map<String, String> edits
});




}
/// @nodoc
class __$AmendmentCopyWithImpl<$Res>
    implements _$AmendmentCopyWith<$Res> {
  __$AmendmentCopyWithImpl(this._self, this._then);

  final _Amendment _self;
  final $Res Function(_Amendment) _then;

/// Create a copy of Amendment
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? summary = null,Object? edits = null,}) {
  return _then(_Amendment(
summary: null == summary ? _self.summary : summary // ignore: cast_nullable_to_non_nullable
as String,edits: null == edits ? _self._edits : edits // ignore: cast_nullable_to_non_nullable
as Map<String, String>,
  ));
}


}

// dart format on
