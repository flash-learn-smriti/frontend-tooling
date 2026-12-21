// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'package_baseline.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$PackageBaseline {

 String get version; Set<String> get deps; Set<String> get devDeps; bool get flutter; Map<String, String> get constraints;
/// Create a copy of PackageBaseline
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PackageBaselineCopyWith<PackageBaseline> get copyWith => _$PackageBaselineCopyWithImpl<PackageBaseline>(this as PackageBaseline, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as PackageBaseline;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PackageBaseline&&(identical(other.version, _this.version) || other.version == _this.version)&&const DeepCollectionEquality().equals(other.deps, _this.deps)&&const DeepCollectionEquality().equals(other.devDeps, _this.devDeps)&&(identical(other.flutter, _this.flutter) || other.flutter == _this.flutter)&&const DeepCollectionEquality().equals(other.constraints, _this.constraints));
}


@override
int get hashCode {
  final _this = this as PackageBaseline;
  return Object.hash(runtimeType,_this.version,const DeepCollectionEquality().hash(_this.deps),const DeepCollectionEquality().hash(_this.devDeps),_this.flutter,const DeepCollectionEquality().hash(_this.constraints));
}

@override
String toString() {
  final _this = this as PackageBaseline;
  return 'PackageBaseline(version: ${_this.version}, deps: ${_this.deps}, devDeps: ${_this.devDeps}, flutter: ${_this.flutter}, constraints: ${_this.constraints})';
}


}

/// @nodoc
abstract mixin class $PackageBaselineCopyWith<$Res>  {
  factory $PackageBaselineCopyWith(PackageBaseline value, $Res Function(PackageBaseline) _then) = _$PackageBaselineCopyWithImpl;
@useResult
$Res call({
 String version, Set<String> deps, Set<String> devDeps, bool flutter, Map<String, String> constraints
});




}
/// @nodoc
class _$PackageBaselineCopyWithImpl<$Res>
    implements $PackageBaselineCopyWith<$Res> {
  _$PackageBaselineCopyWithImpl(this._self, this._then);

  final PackageBaseline _self;
  final $Res Function(PackageBaseline) _then;

/// Create a copy of PackageBaseline
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? version = null,Object? deps = null,Object? devDeps = null,Object? flutter = null,Object? constraints = null,}) {
  return _then(PackageBaseline(
version: null == version ? _self.version : version // ignore: cast_nullable_to_non_nullable
as String,deps: null == deps ? _self.deps : deps // ignore: cast_nullable_to_non_nullable
as Set<String>,devDeps: null == devDeps ? _self.devDeps : devDeps // ignore: cast_nullable_to_non_nullable
as Set<String>,flutter: null == flutter ? _self.flutter : flutter // ignore: cast_nullable_to_non_nullable
as bool,constraints: null == constraints ? _self.constraints : constraints // ignore: cast_nullable_to_non_nullable
as Map<String, String>,
  ));
}

}


/// Adds pattern-matching-related methods to [PackageBaseline].
extension PackageBaselinePatterns on PackageBaseline {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _PackageBaseline value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _PackageBaseline() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _PackageBaseline value)  $default,){
final _that = this;
switch (_that) {
case _PackageBaseline():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _PackageBaseline value)?  $default,){
final _that = this;
switch (_that) {
case _PackageBaseline() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String version,  Set<String> deps,  Set<String> devDeps,  bool flutter,  Map<String, String> constraints)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _PackageBaseline() when $default != null:
return $default(_that.version,_that.deps,_that.devDeps,_that.flutter,_that.constraints);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String version,  Set<String> deps,  Set<String> devDeps,  bool flutter,  Map<String, String> constraints)  $default,) {final _that = this;
switch (_that) {
case _PackageBaseline():
return $default(_that.version,_that.deps,_that.devDeps,_that.flutter,_that.constraints);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String version,  Set<String> deps,  Set<String> devDeps,  bool flutter,  Map<String, String> constraints)?  $default,) {final _that = this;
switch (_that) {
case _PackageBaseline() when $default != null:
return $default(_that.version,_that.deps,_that.devDeps,_that.flutter,_that.constraints);case _:
  return null;

}
}

}

/// @nodoc


class _PackageBaseline implements PackageBaseline {
  const _PackageBaseline({required this.version, required  Set<String> deps, required  Set<String> devDeps, required this.flutter,  Map<String, String> constraints = const <String, String>{}}): _deps = deps,_devDeps = devDeps,_constraints = constraints;
  

@override final  String version;
 final  Set<String> _deps;
@override Set<String> get deps {
  if (_deps is EqualUnmodifiableSetView) return _deps;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableSetView(_deps);
}

 final  Set<String> _devDeps;
@override Set<String> get devDeps {
  if (_devDeps is EqualUnmodifiableSetView) return _devDeps;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableSetView(_devDeps);
}

@override final  bool flutter;
 final  Map<String, String> _constraints;
@override@JsonKey() Map<String, String> get constraints {
  if (_constraints is EqualUnmodifiableMapView) return _constraints;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_constraints);
}


/// Create a copy of PackageBaseline
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PackageBaselineCopyWith<_PackageBaseline> get copyWith => __$PackageBaselineCopyWithImpl<_PackageBaseline>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _PackageBaseline&&(identical(other.version, version) || other.version == version)&&const DeepCollectionEquality().equals(other.deps, _deps)&&const DeepCollectionEquality().equals(other.devDeps, _devDeps)&&(identical(other.flutter, flutter) || other.flutter == flutter)&&const DeepCollectionEquality().equals(other.constraints, _constraints));
}


@override
int get hashCode {
    return Object.hash(runtimeType,version,const DeepCollectionEquality().hash(_deps),const DeepCollectionEquality().hash(_devDeps),flutter,const DeepCollectionEquality().hash(_constraints));
}

@override
String toString() {
    return 'PackageBaseline(version: $version, deps: $deps, devDeps: $devDeps, flutter: $flutter, constraints: $constraints)';
}


}

/// @nodoc
abstract mixin class _$PackageBaselineCopyWith<$Res> implements $PackageBaselineCopyWith<$Res> {
  factory _$PackageBaselineCopyWith(_PackageBaseline value, $Res Function(_PackageBaseline) _then) = __$PackageBaselineCopyWithImpl;
@override @useResult
$Res call({
 String version, Set<String> deps, Set<String> devDeps, bool flutter, Map<String, String> constraints
});




}
/// @nodoc
class __$PackageBaselineCopyWithImpl<$Res>
    implements _$PackageBaselineCopyWith<$Res> {
  __$PackageBaselineCopyWithImpl(this._self, this._then);

  final _PackageBaseline _self;
  final $Res Function(_PackageBaseline) _then;

/// Create a copy of PackageBaseline
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? version = null,Object? deps = null,Object? devDeps = null,Object? flutter = null,Object? constraints = null,}) {
  return _then(_PackageBaseline(
version: null == version ? _self.version : version // ignore: cast_nullable_to_non_nullable
as String,deps: null == deps ? _self._deps : deps // ignore: cast_nullable_to_non_nullable
as Set<String>,devDeps: null == devDeps ? _self._devDeps : devDeps // ignore: cast_nullable_to_non_nullable
as Set<String>,flutter: null == flutter ? _self.flutter : flutter // ignore: cast_nullable_to_non_nullable
as bool,constraints: null == constraints ? _self._constraints : constraints // ignore: cast_nullable_to_non_nullable
as Map<String, String>,
  ));
}


}

// dart format on
