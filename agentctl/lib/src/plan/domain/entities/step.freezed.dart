// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'step.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$TestSpec {

 String get file; List<String> get cases;
/// Create a copy of TestSpec
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$TestSpecCopyWith<TestSpec> get copyWith => _$TestSpecCopyWithImpl<TestSpec>(this as TestSpec, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as TestSpec;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is TestSpec&&(identical(other.file, _this.file) || other.file == _this.file)&&const DeepCollectionEquality().equals(other.cases, _this.cases));
}


@override
int get hashCode {
  final _this = this as TestSpec;
  return Object.hash(runtimeType,_this.file,const DeepCollectionEquality().hash(_this.cases));
}

@override
String toString() {
  final _this = this as TestSpec;
  return 'TestSpec(file: ${_this.file}, cases: ${_this.cases})';
}


}

/// @nodoc
abstract mixin class $TestSpecCopyWith<$Res>  {
  factory $TestSpecCopyWith(TestSpec value, $Res Function(TestSpec) _then) = _$TestSpecCopyWithImpl;
@useResult
$Res call({
 String file, List<String> cases
});




}
/// @nodoc
class _$TestSpecCopyWithImpl<$Res>
    implements $TestSpecCopyWith<$Res> {
  _$TestSpecCopyWithImpl(this._self, this._then);

  final TestSpec _self;
  final $Res Function(TestSpec) _then;

/// Create a copy of TestSpec
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? file = null,Object? cases = null,}) {
  return _then(TestSpec(
file: null == file ? _self.file : file // ignore: cast_nullable_to_non_nullable
as String,cases: null == cases ? _self.cases : cases // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}

}


/// Adds pattern-matching-related methods to [TestSpec].
extension TestSpecPatterns on TestSpec {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _TestSpec value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _TestSpec() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _TestSpec value)  $default,){
final _that = this;
switch (_that) {
case _TestSpec():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _TestSpec value)?  $default,){
final _that = this;
switch (_that) {
case _TestSpec() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String file,  List<String> cases)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _TestSpec() when $default != null:
return $default(_that.file,_that.cases);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String file,  List<String> cases)  $default,) {final _that = this;
switch (_that) {
case _TestSpec():
return $default(_that.file,_that.cases);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String file,  List<String> cases)?  $default,) {final _that = this;
switch (_that) {
case _TestSpec() when $default != null:
return $default(_that.file,_that.cases);case _:
  return null;

}
}

}

/// @nodoc


class _TestSpec implements TestSpec {
  const _TestSpec({required this.file, required  List<String> cases}): _cases = cases;
  

@override final  String file;
 final  List<String> _cases;
@override List<String> get cases {
  if (_cases is EqualUnmodifiableListView) return _cases;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_cases);
}


/// Create a copy of TestSpec
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$TestSpecCopyWith<_TestSpec> get copyWith => __$TestSpecCopyWithImpl<_TestSpec>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _TestSpec&&(identical(other.file, file) || other.file == file)&&const DeepCollectionEquality().equals(other.cases, _cases));
}


@override
int get hashCode {
    return Object.hash(runtimeType,file,const DeepCollectionEquality().hash(_cases));
}

@override
String toString() {
    return 'TestSpec(file: $file, cases: $cases)';
}


}

/// @nodoc
abstract mixin class _$TestSpecCopyWith<$Res> implements $TestSpecCopyWith<$Res> {
  factory _$TestSpecCopyWith(_TestSpec value, $Res Function(_TestSpec) _then) = __$TestSpecCopyWithImpl;
@override @useResult
$Res call({
 String file, List<String> cases
});




}
/// @nodoc
class __$TestSpecCopyWithImpl<$Res>
    implements _$TestSpecCopyWith<$Res> {
  __$TestSpecCopyWithImpl(this._self, this._then);

  final _TestSpec _self;
  final $Res Function(_TestSpec) _then;

/// Create a copy of TestSpec
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? file = null,Object? cases = null,}) {
  return _then(_TestSpec(
file: null == file ? _self.file : file // ignore: cast_nullable_to_non_nullable
as String,cases: null == cases ? _self._cases : cases // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}


}

/// @nodoc
mixin _$CarriedDiagnostic {

 String get rule; String get file; String get clearedBy;
/// Create a copy of CarriedDiagnostic
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CarriedDiagnosticCopyWith<CarriedDiagnostic> get copyWith => _$CarriedDiagnosticCopyWithImpl<CarriedDiagnostic>(this as CarriedDiagnostic, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as CarriedDiagnostic;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CarriedDiagnostic&&(identical(other.rule, _this.rule) || other.rule == _this.rule)&&(identical(other.file, _this.file) || other.file == _this.file)&&(identical(other.clearedBy, _this.clearedBy) || other.clearedBy == _this.clearedBy));
}


@override
int get hashCode {
  final _this = this as CarriedDiagnostic;
  return Object.hash(runtimeType,_this.rule,_this.file,_this.clearedBy);
}

@override
String toString() {
  final _this = this as CarriedDiagnostic;
  return 'CarriedDiagnostic(rule: ${_this.rule}, file: ${_this.file}, clearedBy: ${_this.clearedBy})';
}


}

/// @nodoc
abstract mixin class $CarriedDiagnosticCopyWith<$Res>  {
  factory $CarriedDiagnosticCopyWith(CarriedDiagnostic value, $Res Function(CarriedDiagnostic) _then) = _$CarriedDiagnosticCopyWithImpl;
@useResult
$Res call({
 String rule, String file, String clearedBy
});




}
/// @nodoc
class _$CarriedDiagnosticCopyWithImpl<$Res>
    implements $CarriedDiagnosticCopyWith<$Res> {
  _$CarriedDiagnosticCopyWithImpl(this._self, this._then);

  final CarriedDiagnostic _self;
  final $Res Function(CarriedDiagnostic) _then;

/// Create a copy of CarriedDiagnostic
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? rule = null,Object? file = null,Object? clearedBy = null,}) {
  return _then(CarriedDiagnostic(
rule: null == rule ? _self.rule : rule // ignore: cast_nullable_to_non_nullable
as String,file: null == file ? _self.file : file // ignore: cast_nullable_to_non_nullable
as String,clearedBy: null == clearedBy ? _self.clearedBy : clearedBy // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [CarriedDiagnostic].
extension CarriedDiagnosticPatterns on CarriedDiagnostic {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CarriedDiagnostic value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CarriedDiagnostic() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CarriedDiagnostic value)  $default,){
final _that = this;
switch (_that) {
case _CarriedDiagnostic():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CarriedDiagnostic value)?  $default,){
final _that = this;
switch (_that) {
case _CarriedDiagnostic() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String rule,  String file,  String clearedBy)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CarriedDiagnostic() when $default != null:
return $default(_that.rule,_that.file,_that.clearedBy);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String rule,  String file,  String clearedBy)  $default,) {final _that = this;
switch (_that) {
case _CarriedDiagnostic():
return $default(_that.rule,_that.file,_that.clearedBy);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String rule,  String file,  String clearedBy)?  $default,) {final _that = this;
switch (_that) {
case _CarriedDiagnostic() when $default != null:
return $default(_that.rule,_that.file,_that.clearedBy);case _:
  return null;

}
}

}

/// @nodoc


class _CarriedDiagnostic implements CarriedDiagnostic {
  const _CarriedDiagnostic({required this.rule, required this.file, required this.clearedBy});
  

@override final  String rule;
@override final  String file;
@override final  String clearedBy;

/// Create a copy of CarriedDiagnostic
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CarriedDiagnosticCopyWith<_CarriedDiagnostic> get copyWith => __$CarriedDiagnosticCopyWithImpl<_CarriedDiagnostic>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _CarriedDiagnostic&&(identical(other.rule, rule) || other.rule == rule)&&(identical(other.file, file) || other.file == file)&&(identical(other.clearedBy, clearedBy) || other.clearedBy == clearedBy));
}


@override
int get hashCode {
    return Object.hash(runtimeType,rule,file,clearedBy);
}

@override
String toString() {
    return 'CarriedDiagnostic(rule: $rule, file: $file, clearedBy: $clearedBy)';
}


}

/// @nodoc
abstract mixin class _$CarriedDiagnosticCopyWith<$Res> implements $CarriedDiagnosticCopyWith<$Res> {
  factory _$CarriedDiagnosticCopyWith(_CarriedDiagnostic value, $Res Function(_CarriedDiagnostic) _then) = __$CarriedDiagnosticCopyWithImpl;
@override @useResult
$Res call({
 String rule, String file, String clearedBy
});




}
/// @nodoc
class __$CarriedDiagnosticCopyWithImpl<$Res>
    implements _$CarriedDiagnosticCopyWith<$Res> {
  __$CarriedDiagnosticCopyWithImpl(this._self, this._then);

  final _CarriedDiagnostic _self;
  final $Res Function(_CarriedDiagnostic) _then;

/// Create a copy of CarriedDiagnostic
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? rule = null,Object? file = null,Object? clearedBy = null,}) {
  return _then(_CarriedDiagnostic(
rule: null == rule ? _self.rule : rule // ignore: cast_nullable_to_non_nullable
as String,file: null == file ? _self.file : file // ignore: cast_nullable_to_non_nullable
as String,clearedBy: null == clearedBy ? _self.clearedBy : clearedBy // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc
mixin _$Step {

 String get path; Map<String, Object?> get fields; String get body; List<String> get issues;
/// Create a copy of Step
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$StepCopyWith<Step> get copyWith => _$StepCopyWithImpl<Step>(this as Step, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as Step;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Step&&(identical(other.path, _this.path) || other.path == _this.path)&&const DeepCollectionEquality().equals(other.fields, _this.fields)&&(identical(other.body, _this.body) || other.body == _this.body)&&const DeepCollectionEquality().equals(other.issues, _this.issues));
}


@override
int get hashCode {
  final _this = this as Step;
  return Object.hash(runtimeType,_this.path,const DeepCollectionEquality().hash(_this.fields),_this.body,const DeepCollectionEquality().hash(_this.issues));
}

@override
String toString() {
  final _this = this as Step;
  return 'Step(path: ${_this.path}, fields: ${_this.fields}, body: ${_this.body}, issues: ${_this.issues})';
}


}

/// @nodoc
abstract mixin class $StepCopyWith<$Res>  {
  factory $StepCopyWith(Step value, $Res Function(Step) _then) = _$StepCopyWithImpl;
@useResult
$Res call({
 String path, Map<String, Object?> fields, String body, List<String> issues
});




}
/// @nodoc
class _$StepCopyWithImpl<$Res>
    implements $StepCopyWith<$Res> {
  _$StepCopyWithImpl(this._self, this._then);

  final Step _self;
  final $Res Function(Step) _then;

/// Create a copy of Step
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? path = null,Object? fields = null,Object? body = null,Object? issues = null,}) {
  return _then(Step(
path: null == path ? _self.path : path // ignore: cast_nullable_to_non_nullable
as String,fields: null == fields ? _self.fields : fields // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>,body: null == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String,issues: null == issues ? _self.issues : issues // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}

}


/// Adds pattern-matching-related methods to [Step].
extension StepPatterns on Step {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Step value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Step() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Step value)  $default,){
final _that = this;
switch (_that) {
case _Step():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Step value)?  $default,){
final _that = this;
switch (_that) {
case _Step() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String path,  Map<String, Object?> fields,  String body,  List<String> issues)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Step() when $default != null:
return $default(_that.path,_that.fields,_that.body,_that.issues);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String path,  Map<String, Object?> fields,  String body,  List<String> issues)  $default,) {final _that = this;
switch (_that) {
case _Step():
return $default(_that.path,_that.fields,_that.body,_that.issues);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String path,  Map<String, Object?> fields,  String body,  List<String> issues)?  $default,) {final _that = this;
switch (_that) {
case _Step() when $default != null:
return $default(_that.path,_that.fields,_that.body,_that.issues);case _:
  return null;

}
}

}

/// @nodoc


class _Step extends Step {
  const _Step({required this.path, required  Map<String, Object?> fields, required this.body, required  List<String> issues}): _fields = fields,_issues = issues,super._();
  

@override final  String path;
 final  Map<String, Object?> _fields;
@override Map<String, Object?> get fields {
  if (_fields is EqualUnmodifiableMapView) return _fields;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_fields);
}

@override final  String body;
 final  List<String> _issues;
@override List<String> get issues {
  if (_issues is EqualUnmodifiableListView) return _issues;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_issues);
}


/// Create a copy of Step
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$StepCopyWith<_Step> get copyWith => __$StepCopyWithImpl<_Step>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Step&&(identical(other.path, path) || other.path == path)&&const DeepCollectionEquality().equals(other.fields, _fields)&&(identical(other.body, body) || other.body == body)&&const DeepCollectionEquality().equals(other.issues, _issues));
}


@override
int get hashCode {
    return Object.hash(runtimeType,path,const DeepCollectionEquality().hash(_fields),body,const DeepCollectionEquality().hash(_issues));
}

@override
String toString() {
    return 'Step(path: $path, fields: $fields, body: $body, issues: $issues)';
}


}

/// @nodoc
abstract mixin class _$StepCopyWith<$Res> implements $StepCopyWith<$Res> {
  factory _$StepCopyWith(_Step value, $Res Function(_Step) _then) = __$StepCopyWithImpl;
@override @useResult
$Res call({
 String path, Map<String, Object?> fields, String body, List<String> issues
});




}
/// @nodoc
class __$StepCopyWithImpl<$Res>
    implements _$StepCopyWith<$Res> {
  __$StepCopyWithImpl(this._self, this._then);

  final _Step _self;
  final $Res Function(_Step) _then;

/// Create a copy of Step
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? path = null,Object? fields = null,Object? body = null,Object? issues = null,}) {
  return _then(_Step(
path: null == path ? _self.path : path // ignore: cast_nullable_to_non_nullable
as String,fields: null == fields ? _self._fields : fields // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>,body: null == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String,issues: null == issues ? _self._issues : issues // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}


}

// dart format on
