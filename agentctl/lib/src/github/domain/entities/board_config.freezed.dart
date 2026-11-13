// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'board_config.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$BoardConfig {

 String get owner; int get number;/// `status`, `priority`, `size`, `estimate`, `start`, `target` → field name.
 Map<String, String> get fields;/// Status → its option name on the board.
 Map<BoardStatus, String> get statuses;
/// Create a copy of BoardConfig
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BoardConfigCopyWith<BoardConfig> get copyWith => _$BoardConfigCopyWithImpl<BoardConfig>(this as BoardConfig, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as BoardConfig;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BoardConfig&&(identical(other.owner, _this.owner) || other.owner == _this.owner)&&(identical(other.number, _this.number) || other.number == _this.number)&&const DeepCollectionEquality().equals(other.fields, _this.fields)&&const DeepCollectionEquality().equals(other.statuses, _this.statuses));
}


@override
int get hashCode {
  final _this = this as BoardConfig;
  return Object.hash(runtimeType,_this.owner,_this.number,const DeepCollectionEquality().hash(_this.fields),const DeepCollectionEquality().hash(_this.statuses));
}

@override
String toString() {
  final _this = this as BoardConfig;
  return 'BoardConfig(owner: ${_this.owner}, number: ${_this.number}, fields: ${_this.fields}, statuses: ${_this.statuses})';
}


}

/// @nodoc
abstract mixin class $BoardConfigCopyWith<$Res>  {
  factory $BoardConfigCopyWith(BoardConfig value, $Res Function(BoardConfig) _then) = _$BoardConfigCopyWithImpl;
@useResult
$Res call({
 String owner, int number, Map<String, String> fields, Map<BoardStatus, String> statuses
});




}
/// @nodoc
class _$BoardConfigCopyWithImpl<$Res>
    implements $BoardConfigCopyWith<$Res> {
  _$BoardConfigCopyWithImpl(this._self, this._then);

  final BoardConfig _self;
  final $Res Function(BoardConfig) _then;

/// Create a copy of BoardConfig
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? owner = null,Object? number = null,Object? fields = null,Object? statuses = null,}) {
  return _then(BoardConfig(
owner: null == owner ? _self.owner : owner // ignore: cast_nullable_to_non_nullable
as String,number: null == number ? _self.number : number // ignore: cast_nullable_to_non_nullable
as int,fields: null == fields ? _self.fields : fields // ignore: cast_nullable_to_non_nullable
as Map<String, String>,statuses: null == statuses ? _self.statuses : statuses // ignore: cast_nullable_to_non_nullable
as Map<BoardStatus, String>,
  ));
}

}


/// Adds pattern-matching-related methods to [BoardConfig].
extension BoardConfigPatterns on BoardConfig {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BoardConfig value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BoardConfig() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BoardConfig value)  $default,){
final _that = this;
switch (_that) {
case _BoardConfig():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BoardConfig value)?  $default,){
final _that = this;
switch (_that) {
case _BoardConfig() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String owner,  int number,  Map<String, String> fields,  Map<BoardStatus, String> statuses)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BoardConfig() when $default != null:
return $default(_that.owner,_that.number,_that.fields,_that.statuses);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String owner,  int number,  Map<String, String> fields,  Map<BoardStatus, String> statuses)  $default,) {final _that = this;
switch (_that) {
case _BoardConfig():
return $default(_that.owner,_that.number,_that.fields,_that.statuses);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String owner,  int number,  Map<String, String> fields,  Map<BoardStatus, String> statuses)?  $default,) {final _that = this;
switch (_that) {
case _BoardConfig() when $default != null:
return $default(_that.owner,_that.number,_that.fields,_that.statuses);case _:
  return null;

}
}

}

/// @nodoc


class _BoardConfig implements BoardConfig {
  const _BoardConfig({required this.owner, required this.number, required  Map<String, String> fields, required  Map<BoardStatus, String> statuses}): _fields = fields,_statuses = statuses;
  

@override final  String owner;
@override final  int number;
/// `status`, `priority`, `size`, `estimate`, `start`, `target` → field name.
 final  Map<String, String> _fields;
/// `status`, `priority`, `size`, `estimate`, `start`, `target` → field name.
@override Map<String, String> get fields {
  if (_fields is EqualUnmodifiableMapView) return _fields;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_fields);
}

/// Status → its option name on the board.
 final  Map<BoardStatus, String> _statuses;
/// Status → its option name on the board.
@override Map<BoardStatus, String> get statuses {
  if (_statuses is EqualUnmodifiableMapView) return _statuses;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_statuses);
}


/// Create a copy of BoardConfig
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BoardConfigCopyWith<_BoardConfig> get copyWith => __$BoardConfigCopyWithImpl<_BoardConfig>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _BoardConfig&&(identical(other.owner, owner) || other.owner == owner)&&(identical(other.number, number) || other.number == number)&&const DeepCollectionEquality().equals(other.fields, _fields)&&const DeepCollectionEquality().equals(other.statuses, _statuses));
}


@override
int get hashCode {
    return Object.hash(runtimeType,owner,number,const DeepCollectionEquality().hash(_fields),const DeepCollectionEquality().hash(_statuses));
}

@override
String toString() {
    return 'BoardConfig(owner: $owner, number: $number, fields: $fields, statuses: $statuses)';
}


}

/// @nodoc
abstract mixin class _$BoardConfigCopyWith<$Res> implements $BoardConfigCopyWith<$Res> {
  factory _$BoardConfigCopyWith(_BoardConfig value, $Res Function(_BoardConfig) _then) = __$BoardConfigCopyWithImpl;
@override @useResult
$Res call({
 String owner, int number, Map<String, String> fields, Map<BoardStatus, String> statuses
});




}
/// @nodoc
class __$BoardConfigCopyWithImpl<$Res>
    implements _$BoardConfigCopyWith<$Res> {
  __$BoardConfigCopyWithImpl(this._self, this._then);

  final _BoardConfig _self;
  final $Res Function(_BoardConfig) _then;

/// Create a copy of BoardConfig
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? owner = null,Object? number = null,Object? fields = null,Object? statuses = null,}) {
  return _then(_BoardConfig(
owner: null == owner ? _self.owner : owner // ignore: cast_nullable_to_non_nullable
as String,number: null == number ? _self.number : number // ignore: cast_nullable_to_non_nullable
as int,fields: null == fields ? _self._fields : fields // ignore: cast_nullable_to_non_nullable
as Map<String, String>,statuses: null == statuses ? _self._statuses : statuses // ignore: cast_nullable_to_non_nullable
as Map<BoardStatus, String>,
  ));
}


}

// dart format on
