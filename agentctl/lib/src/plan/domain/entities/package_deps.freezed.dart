// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'package_deps.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$PackageDeps {

 List<String> get add; List<String> get remove; List<String> get upgrade;
/// Create a copy of PackageDeps
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PackageDepsCopyWith<PackageDeps> get copyWith => _$PackageDepsCopyWithImpl<PackageDeps>(this as PackageDeps, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as PackageDeps;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PackageDeps&&const DeepCollectionEquality().equals(other.add, _this.add)&&const DeepCollectionEquality().equals(other.remove, _this.remove)&&const DeepCollectionEquality().equals(other.upgrade, _this.upgrade));
}


@override
int get hashCode {
  final _this = this as PackageDeps;
  return Object.hash(runtimeType,const DeepCollectionEquality().hash(_this.add),const DeepCollectionEquality().hash(_this.remove),const DeepCollectionEquality().hash(_this.upgrade));
}

@override
String toString() {
  final _this = this as PackageDeps;
  return 'PackageDeps(add: ${_this.add}, remove: ${_this.remove}, upgrade: ${_this.upgrade})';
}


}

/// @nodoc
abstract mixin class $PackageDepsCopyWith<$Res>  {
  factory $PackageDepsCopyWith(PackageDeps value, $Res Function(PackageDeps) _then) = _$PackageDepsCopyWithImpl;
@useResult
$Res call({
 List<String> add, List<String> remove, List<String> upgrade
});




}
/// @nodoc
class _$PackageDepsCopyWithImpl<$Res>
    implements $PackageDepsCopyWith<$Res> {
  _$PackageDepsCopyWithImpl(this._self, this._then);

  final PackageDeps _self;
  final $Res Function(PackageDeps) _then;

/// Create a copy of PackageDeps
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? add = null,Object? remove = null,Object? upgrade = null,}) {
  return _then(PackageDeps(
add: null == add ? _self.add : add // ignore: cast_nullable_to_non_nullable
as List<String>,remove: null == remove ? _self.remove : remove // ignore: cast_nullable_to_non_nullable
as List<String>,upgrade: null == upgrade ? _self.upgrade : upgrade // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}

}


/// Adds pattern-matching-related methods to [PackageDeps].
extension PackageDepsPatterns on PackageDeps {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _PackageDeps value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _PackageDeps() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _PackageDeps value)  $default,){
final _that = this;
switch (_that) {
case _PackageDeps():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _PackageDeps value)?  $default,){
final _that = this;
switch (_that) {
case _PackageDeps() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( List<String> add,  List<String> remove,  List<String> upgrade)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _PackageDeps() when $default != null:
return $default(_that.add,_that.remove,_that.upgrade);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( List<String> add,  List<String> remove,  List<String> upgrade)  $default,) {final _that = this;
switch (_that) {
case _PackageDeps():
return $default(_that.add,_that.remove,_that.upgrade);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( List<String> add,  List<String> remove,  List<String> upgrade)?  $default,) {final _that = this;
switch (_that) {
case _PackageDeps() when $default != null:
return $default(_that.add,_that.remove,_that.upgrade);case _:
  return null;

}
}

}

/// @nodoc


class _PackageDeps extends PackageDeps {
  const _PackageDeps({ List<String> add = const <String>[],  List<String> remove = const <String>[],  List<String> upgrade = const <String>[]}): _add = add,_remove = remove,_upgrade = upgrade,super._();
  

 final  List<String> _add;
@override@JsonKey() List<String> get add {
  if (_add is EqualUnmodifiableListView) return _add;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_add);
}

 final  List<String> _remove;
@override@JsonKey() List<String> get remove {
  if (_remove is EqualUnmodifiableListView) return _remove;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_remove);
}

 final  List<String> _upgrade;
@override@JsonKey() List<String> get upgrade {
  if (_upgrade is EqualUnmodifiableListView) return _upgrade;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_upgrade);
}


/// Create a copy of PackageDeps
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PackageDepsCopyWith<_PackageDeps> get copyWith => __$PackageDepsCopyWithImpl<_PackageDeps>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _PackageDeps&&const DeepCollectionEquality().equals(other.add, _add)&&const DeepCollectionEquality().equals(other.remove, _remove)&&const DeepCollectionEquality().equals(other.upgrade, _upgrade));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_add),const DeepCollectionEquality().hash(_remove),const DeepCollectionEquality().hash(_upgrade));
}

@override
String toString() {
    return 'PackageDeps(add: $add, remove: $remove, upgrade: $upgrade)';
}


}

/// @nodoc
abstract mixin class _$PackageDepsCopyWith<$Res> implements $PackageDepsCopyWith<$Res> {
  factory _$PackageDepsCopyWith(_PackageDeps value, $Res Function(_PackageDeps) _then) = __$PackageDepsCopyWithImpl;
@override @useResult
$Res call({
 List<String> add, List<String> remove, List<String> upgrade
});




}
/// @nodoc
class __$PackageDepsCopyWithImpl<$Res>
    implements _$PackageDepsCopyWith<$Res> {
  __$PackageDepsCopyWithImpl(this._self, this._then);

  final _PackageDeps _self;
  final $Res Function(_PackageDeps) _then;

/// Create a copy of PackageDeps
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? add = null,Object? remove = null,Object? upgrade = null,}) {
  return _then(_PackageDeps(
add: null == add ? _self._add : add // ignore: cast_nullable_to_non_nullable
as List<String>,remove: null == remove ? _self._remove : remove // ignore: cast_nullable_to_non_nullable
as List<String>,upgrade: null == upgrade ? _self._upgrade : upgrade // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}


}

// dart format on
