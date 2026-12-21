// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'dep_entry.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$DepEntry {

 String get name; String? get constraint; bool get dev;
/// Create a copy of DepEntry
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$DepEntryCopyWith<DepEntry> get copyWith => _$DepEntryCopyWithImpl<DepEntry>(this as DepEntry, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as DepEntry;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is DepEntry&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.constraint, _this.constraint) || other.constraint == _this.constraint)&&(identical(other.dev, _this.dev) || other.dev == _this.dev));
}


@override
int get hashCode {
  final _this = this as DepEntry;
  return Object.hash(runtimeType,_this.name,_this.constraint,_this.dev);
}

@override
String toString() {
  final _this = this as DepEntry;
  return 'DepEntry(name: ${_this.name}, constraint: ${_this.constraint}, dev: ${_this.dev})';
}


}

/// @nodoc
abstract mixin class $DepEntryCopyWith<$Res>  {
  factory $DepEntryCopyWith(DepEntry value, $Res Function(DepEntry) _then) = _$DepEntryCopyWithImpl;
@useResult
$Res call({
 String name, String? constraint, bool dev
});




}
/// @nodoc
class _$DepEntryCopyWithImpl<$Res>
    implements $DepEntryCopyWith<$Res> {
  _$DepEntryCopyWithImpl(this._self, this._then);

  final DepEntry _self;
  final $Res Function(DepEntry) _then;

/// Create a copy of DepEntry
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? name = null,Object? constraint = freezed,Object? dev = null,}) {
  return _then(DepEntry(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,constraint: freezed == constraint ? _self.constraint : constraint // ignore: cast_nullable_to_non_nullable
as String?,dev: null == dev ? _self.dev : dev // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [DepEntry].
extension DepEntryPatterns on DepEntry {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _DepEntry value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _DepEntry() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _DepEntry value)  $default,){
final _that = this;
switch (_that) {
case _DepEntry():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _DepEntry value)?  $default,){
final _that = this;
switch (_that) {
case _DepEntry() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String name,  String? constraint,  bool dev)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _DepEntry() when $default != null:
return $default(_that.name,_that.constraint,_that.dev);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String name,  String? constraint,  bool dev)  $default,) {final _that = this;
switch (_that) {
case _DepEntry():
return $default(_that.name,_that.constraint,_that.dev);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String name,  String? constraint,  bool dev)?  $default,) {final _that = this;
switch (_that) {
case _DepEntry() when $default != null:
return $default(_that.name,_that.constraint,_that.dev);case _:
  return null;

}
}

}

/// @nodoc


class _DepEntry extends DepEntry {
  const _DepEntry({required this.name, this.constraint, this.dev = false}): super._();
  

@override final  String name;
@override final  String? constraint;
@override@JsonKey() final  bool dev;

/// Create a copy of DepEntry
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$DepEntryCopyWith<_DepEntry> get copyWith => __$DepEntryCopyWithImpl<_DepEntry>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _DepEntry&&(identical(other.name, name) || other.name == name)&&(identical(other.constraint, constraint) || other.constraint == constraint)&&(identical(other.dev, dev) || other.dev == dev));
}


@override
int get hashCode {
    return Object.hash(runtimeType,name,constraint,dev);
}

@override
String toString() {
    return 'DepEntry(name: $name, constraint: $constraint, dev: $dev)';
}


}

/// @nodoc
abstract mixin class _$DepEntryCopyWith<$Res> implements $DepEntryCopyWith<$Res> {
  factory _$DepEntryCopyWith(_DepEntry value, $Res Function(_DepEntry) _then) = __$DepEntryCopyWithImpl;
@override @useResult
$Res call({
 String name, String? constraint, bool dev
});




}
/// @nodoc
class __$DepEntryCopyWithImpl<$Res>
    implements _$DepEntryCopyWith<$Res> {
  __$DepEntryCopyWithImpl(this._self, this._then);

  final _DepEntry _self;
  final $Res Function(_DepEntry) _then;

/// Create a copy of DepEntry
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? name = null,Object? constraint = freezed,Object? dev = null,}) {
  return _then(_DepEntry(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,constraint: freezed == constraint ? _self.constraint : constraint // ignore: cast_nullable_to_non_nullable
as String?,dev: null == dev ? _self.dev : dev // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

// dart format on
