// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'note_migration.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$NoteMigration {

 Map<String, String> get writes; List<String> get conflicts;
/// Create a copy of NoteMigration
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$NoteMigrationCopyWith<NoteMigration> get copyWith => _$NoteMigrationCopyWithImpl<NoteMigration>(this as NoteMigration, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as NoteMigration;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is NoteMigration&&const DeepCollectionEquality().equals(other.writes, _this.writes)&&const DeepCollectionEquality().equals(other.conflicts, _this.conflicts));
}


@override
int get hashCode {
  final _this = this as NoteMigration;
  return Object.hash(runtimeType,const DeepCollectionEquality().hash(_this.writes),const DeepCollectionEquality().hash(_this.conflicts));
}

@override
String toString() {
  final _this = this as NoteMigration;
  return 'NoteMigration(writes: ${_this.writes}, conflicts: ${_this.conflicts})';
}


}

/// @nodoc
abstract mixin class $NoteMigrationCopyWith<$Res>  {
  factory $NoteMigrationCopyWith(NoteMigration value, $Res Function(NoteMigration) _then) = _$NoteMigrationCopyWithImpl;
@useResult
$Res call({
 Map<String, String> writes, List<String> conflicts
});




}
/// @nodoc
class _$NoteMigrationCopyWithImpl<$Res>
    implements $NoteMigrationCopyWith<$Res> {
  _$NoteMigrationCopyWithImpl(this._self, this._then);

  final NoteMigration _self;
  final $Res Function(NoteMigration) _then;

/// Create a copy of NoteMigration
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? writes = null,Object? conflicts = null,}) {
  return _then(NoteMigration(
writes: null == writes ? _self.writes : writes // ignore: cast_nullable_to_non_nullable
as Map<String, String>,conflicts: null == conflicts ? _self.conflicts : conflicts // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}

}


/// Adds pattern-matching-related methods to [NoteMigration].
extension NoteMigrationPatterns on NoteMigration {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _NoteMigration value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _NoteMigration() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _NoteMigration value)  $default,){
final _that = this;
switch (_that) {
case _NoteMigration():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _NoteMigration value)?  $default,){
final _that = this;
switch (_that) {
case _NoteMigration() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( Map<String, String> writes,  List<String> conflicts)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _NoteMigration() when $default != null:
return $default(_that.writes,_that.conflicts);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( Map<String, String> writes,  List<String> conflicts)  $default,) {final _that = this;
switch (_that) {
case _NoteMigration():
return $default(_that.writes,_that.conflicts);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( Map<String, String> writes,  List<String> conflicts)?  $default,) {final _that = this;
switch (_that) {
case _NoteMigration() when $default != null:
return $default(_that.writes,_that.conflicts);case _:
  return null;

}
}

}

/// @nodoc


class _NoteMigration implements NoteMigration {
  const _NoteMigration({required  Map<String, String> writes, required  List<String> conflicts}): _writes = writes,_conflicts = conflicts;
  

 final  Map<String, String> _writes;
@override Map<String, String> get writes {
  if (_writes is EqualUnmodifiableMapView) return _writes;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_writes);
}

 final  List<String> _conflicts;
@override List<String> get conflicts {
  if (_conflicts is EqualUnmodifiableListView) return _conflicts;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_conflicts);
}


/// Create a copy of NoteMigration
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$NoteMigrationCopyWith<_NoteMigration> get copyWith => __$NoteMigrationCopyWithImpl<_NoteMigration>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _NoteMigration&&const DeepCollectionEquality().equals(other.writes, _writes)&&const DeepCollectionEquality().equals(other.conflicts, _conflicts));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_writes),const DeepCollectionEquality().hash(_conflicts));
}

@override
String toString() {
    return 'NoteMigration(writes: $writes, conflicts: $conflicts)';
}


}

/// @nodoc
abstract mixin class _$NoteMigrationCopyWith<$Res> implements $NoteMigrationCopyWith<$Res> {
  factory _$NoteMigrationCopyWith(_NoteMigration value, $Res Function(_NoteMigration) _then) = __$NoteMigrationCopyWithImpl;
@override @useResult
$Res call({
 Map<String, String> writes, List<String> conflicts
});




}
/// @nodoc
class __$NoteMigrationCopyWithImpl<$Res>
    implements _$NoteMigrationCopyWith<$Res> {
  __$NoteMigrationCopyWithImpl(this._self, this._then);

  final _NoteMigration _self;
  final $Res Function(_NoteMigration) _then;

/// Create a copy of NoteMigration
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? writes = null,Object? conflicts = null,}) {
  return _then(_NoteMigration(
writes: null == writes ? _self._writes : writes // ignore: cast_nullable_to_non_nullable
as Map<String, String>,conflicts: null == conflicts ? _self._conflicts : conflicts // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}


}

// dart format on
