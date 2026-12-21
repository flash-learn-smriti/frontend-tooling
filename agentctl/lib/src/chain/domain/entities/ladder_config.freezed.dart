// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'ladder_config.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$RoleRungs {

 int? get start; int? get max;
/// Create a copy of RoleRungs
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RoleRungsCopyWith<RoleRungs> get copyWith => _$RoleRungsCopyWithImpl<RoleRungs>(this as RoleRungs, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as RoleRungs;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is RoleRungs&&(identical(other.start, _this.start) || other.start == _this.start)&&(identical(other.max, _this.max) || other.max == _this.max));
}


@override
int get hashCode {
  final _this = this as RoleRungs;
  return Object.hash(runtimeType,_this.start,_this.max);
}

@override
String toString() {
  final _this = this as RoleRungs;
  return 'RoleRungs(start: ${_this.start}, max: ${_this.max})';
}


}

/// @nodoc
abstract mixin class $RoleRungsCopyWith<$Res>  {
  factory $RoleRungsCopyWith(RoleRungs value, $Res Function(RoleRungs) _then) = _$RoleRungsCopyWithImpl;
@useResult
$Res call({
 int? start, int? max
});




}
/// @nodoc
class _$RoleRungsCopyWithImpl<$Res>
    implements $RoleRungsCopyWith<$Res> {
  _$RoleRungsCopyWithImpl(this._self, this._then);

  final RoleRungs _self;
  final $Res Function(RoleRungs) _then;

/// Create a copy of RoleRungs
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? start = freezed,Object? max = freezed,}) {
  return _then(RoleRungs(
start: freezed == start ? _self.start : start // ignore: cast_nullable_to_non_nullable
as int?,max: freezed == max ? _self.max : max // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}

}


/// Adds pattern-matching-related methods to [RoleRungs].
extension RoleRungsPatterns on RoleRungs {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _RoleRungs value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _RoleRungs() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _RoleRungs value)  $default,){
final _that = this;
switch (_that) {
case _RoleRungs():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _RoleRungs value)?  $default,){
final _that = this;
switch (_that) {
case _RoleRungs() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int? start,  int? max)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _RoleRungs() when $default != null:
return $default(_that.start,_that.max);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int? start,  int? max)  $default,) {final _that = this;
switch (_that) {
case _RoleRungs():
return $default(_that.start,_that.max);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int? start,  int? max)?  $default,) {final _that = this;
switch (_that) {
case _RoleRungs() when $default != null:
return $default(_that.start,_that.max);case _:
  return null;

}
}

}

/// @nodoc


class _RoleRungs implements RoleRungs {
  const _RoleRungs({this.start, this.max});
  

@override final  int? start;
@override final  int? max;

/// Create a copy of RoleRungs
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$RoleRungsCopyWith<_RoleRungs> get copyWith => __$RoleRungsCopyWithImpl<_RoleRungs>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _RoleRungs&&(identical(other.start, start) || other.start == start)&&(identical(other.max, max) || other.max == max));
}


@override
int get hashCode {
    return Object.hash(runtimeType,start,max);
}

@override
String toString() {
    return 'RoleRungs(start: $start, max: $max)';
}


}

/// @nodoc
abstract mixin class _$RoleRungsCopyWith<$Res> implements $RoleRungsCopyWith<$Res> {
  factory _$RoleRungsCopyWith(_RoleRungs value, $Res Function(_RoleRungs) _then) = __$RoleRungsCopyWithImpl;
@override @useResult
$Res call({
 int? start, int? max
});




}
/// @nodoc
class __$RoleRungsCopyWithImpl<$Res>
    implements _$RoleRungsCopyWith<$Res> {
  __$RoleRungsCopyWithImpl(this._self, this._then);

  final _RoleRungs _self;
  final $Res Function(_RoleRungs) _then;

/// Create a copy of RoleRungs
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? start = freezed,Object? max = freezed,}) {
  return _then(_RoleRungs(
start: freezed == start ? _self.start : start // ignore: cast_nullable_to_non_nullable
as int?,max: freezed == max ? _self.max : max // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}


}

/// @nodoc
mixin _$LadderConfig {

 List<defs.Rung> get rungs; Map<String, RoleRungs> get roles;
/// Create a copy of LadderConfig
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LadderConfigCopyWith<LadderConfig> get copyWith => _$LadderConfigCopyWithImpl<LadderConfig>(this as LadderConfig, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as LadderConfig;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LadderConfig&&const DeepCollectionEquality().equals(other.rungs, _this.rungs)&&const DeepCollectionEquality().equals(other.roles, _this.roles));
}


@override
int get hashCode {
  final _this = this as LadderConfig;
  return Object.hash(runtimeType,const DeepCollectionEquality().hash(_this.rungs),const DeepCollectionEquality().hash(_this.roles));
}

@override
String toString() {
  final _this = this as LadderConfig;
  return 'LadderConfig(rungs: ${_this.rungs}, roles: ${_this.roles})';
}


}

/// @nodoc
abstract mixin class $LadderConfigCopyWith<$Res>  {
  factory $LadderConfigCopyWith(LadderConfig value, $Res Function(LadderConfig) _then) = _$LadderConfigCopyWithImpl;
@useResult
$Res call({
 List<defs.Rung> rungs, Map<String, RoleRungs> roles
});




}
/// @nodoc
class _$LadderConfigCopyWithImpl<$Res>
    implements $LadderConfigCopyWith<$Res> {
  _$LadderConfigCopyWithImpl(this._self, this._then);

  final LadderConfig _self;
  final $Res Function(LadderConfig) _then;

/// Create a copy of LadderConfig
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? rungs = null,Object? roles = null,}) {
  return _then(LadderConfig(
rungs: null == rungs ? _self.rungs : rungs // ignore: cast_nullable_to_non_nullable
as List<defs.Rung>,roles: null == roles ? _self.roles : roles // ignore: cast_nullable_to_non_nullable
as Map<String, RoleRungs>,
  ));
}

}


/// Adds pattern-matching-related methods to [LadderConfig].
extension LadderConfigPatterns on LadderConfig {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LadderConfig value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LadderConfig() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LadderConfig value)  $default,){
final _that = this;
switch (_that) {
case _LadderConfig():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LadderConfig value)?  $default,){
final _that = this;
switch (_that) {
case _LadderConfig() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( List<defs.Rung> rungs,  Map<String, RoleRungs> roles)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LadderConfig() when $default != null:
return $default(_that.rungs,_that.roles);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( List<defs.Rung> rungs,  Map<String, RoleRungs> roles)  $default,) {final _that = this;
switch (_that) {
case _LadderConfig():
return $default(_that.rungs,_that.roles);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( List<defs.Rung> rungs,  Map<String, RoleRungs> roles)?  $default,) {final _that = this;
switch (_that) {
case _LadderConfig() when $default != null:
return $default(_that.rungs,_that.roles);case _:
  return null;

}
}

}

/// @nodoc


class _LadderConfig extends LadderConfig {
  const _LadderConfig({ List<defs.Rung> rungs = defs.ladder,  Map<String, RoleRungs> roles = const <String, RoleRungs>{}}): _rungs = rungs,_roles = roles,super._();
  

 final  List<defs.Rung> _rungs;
@override@JsonKey() List<defs.Rung> get rungs {
  if (_rungs is EqualUnmodifiableListView) return _rungs;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_rungs);
}

 final  Map<String, RoleRungs> _roles;
@override@JsonKey() Map<String, RoleRungs> get roles {
  if (_roles is EqualUnmodifiableMapView) return _roles;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_roles);
}


/// Create a copy of LadderConfig
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LadderConfigCopyWith<_LadderConfig> get copyWith => __$LadderConfigCopyWithImpl<_LadderConfig>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _LadderConfig&&const DeepCollectionEquality().equals(other.rungs, _rungs)&&const DeepCollectionEquality().equals(other.roles, _roles));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_rungs),const DeepCollectionEquality().hash(_roles));
}

@override
String toString() {
    return 'LadderConfig(rungs: $rungs, roles: $roles)';
}


}

/// @nodoc
abstract mixin class _$LadderConfigCopyWith<$Res> implements $LadderConfigCopyWith<$Res> {
  factory _$LadderConfigCopyWith(_LadderConfig value, $Res Function(_LadderConfig) _then) = __$LadderConfigCopyWithImpl;
@override @useResult
$Res call({
 List<defs.Rung> rungs, Map<String, RoleRungs> roles
});




}
/// @nodoc
class __$LadderConfigCopyWithImpl<$Res>
    implements _$LadderConfigCopyWith<$Res> {
  __$LadderConfigCopyWithImpl(this._self, this._then);

  final _LadderConfig _self;
  final $Res Function(_LadderConfig) _then;

/// Create a copy of LadderConfig
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? rungs = null,Object? roles = null,}) {
  return _then(_LadderConfig(
rungs: null == rungs ? _self._rungs : rungs // ignore: cast_nullable_to_non_nullable
as List<defs.Rung>,roles: null == roles ? _self._roles : roles // ignore: cast_nullable_to_non_nullable
as Map<String, RoleRungs>,
  ));
}


}

// dart format on
