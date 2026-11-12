// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'linked_note.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$LinkedNote {

 String get path; String get name; String get body; String? get topic; String? get kind; String? get id; bool get specNote;
/// Create a copy of LinkedNote
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LinkedNoteCopyWith<LinkedNote> get copyWith => _$LinkedNoteCopyWithImpl<LinkedNote>(this as LinkedNote, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as LinkedNote;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LinkedNote&&(identical(other.path, _this.path) || other.path == _this.path)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.body, _this.body) || other.body == _this.body)&&(identical(other.topic, _this.topic) || other.topic == _this.topic)&&(identical(other.kind, _this.kind) || other.kind == _this.kind)&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.specNote, _this.specNote) || other.specNote == _this.specNote));
}


@override
int get hashCode {
  final _this = this as LinkedNote;
  return Object.hash(runtimeType,_this.path,_this.name,_this.body,_this.topic,_this.kind,_this.id,_this.specNote);
}

@override
String toString() {
  final _this = this as LinkedNote;
  return 'LinkedNote(path: ${_this.path}, name: ${_this.name}, body: ${_this.body}, topic: ${_this.topic}, kind: ${_this.kind}, id: ${_this.id}, specNote: ${_this.specNote})';
}


}

/// @nodoc
abstract mixin class $LinkedNoteCopyWith<$Res>  {
  factory $LinkedNoteCopyWith(LinkedNote value, $Res Function(LinkedNote) _then) = _$LinkedNoteCopyWithImpl;
@useResult
$Res call({
 String path, String name, String body, String? topic, String? kind, String? id, bool specNote
});




}
/// @nodoc
class _$LinkedNoteCopyWithImpl<$Res>
    implements $LinkedNoteCopyWith<$Res> {
  _$LinkedNoteCopyWithImpl(this._self, this._then);

  final LinkedNote _self;
  final $Res Function(LinkedNote) _then;

/// Create a copy of LinkedNote
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? path = null,Object? name = null,Object? body = null,Object? topic = freezed,Object? kind = freezed,Object? id = freezed,Object? specNote = null,}) {
  return _then(LinkedNote(
path: null == path ? _self.path : path // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,body: null == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String,topic: freezed == topic ? _self.topic : topic // ignore: cast_nullable_to_non_nullable
as String?,kind: freezed == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as String?,id: freezed == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String?,specNote: null == specNote ? _self.specNote : specNote // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [LinkedNote].
extension LinkedNotePatterns on LinkedNote {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LinkedNote value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LinkedNote() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LinkedNote value)  $default,){
final _that = this;
switch (_that) {
case _LinkedNote():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LinkedNote value)?  $default,){
final _that = this;
switch (_that) {
case _LinkedNote() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String path,  String name,  String body,  String? topic,  String? kind,  String? id,  bool specNote)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LinkedNote() when $default != null:
return $default(_that.path,_that.name,_that.body,_that.topic,_that.kind,_that.id,_that.specNote);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String path,  String name,  String body,  String? topic,  String? kind,  String? id,  bool specNote)  $default,) {final _that = this;
switch (_that) {
case _LinkedNote():
return $default(_that.path,_that.name,_that.body,_that.topic,_that.kind,_that.id,_that.specNote);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String path,  String name,  String body,  String? topic,  String? kind,  String? id,  bool specNote)?  $default,) {final _that = this;
switch (_that) {
case _LinkedNote() when $default != null:
return $default(_that.path,_that.name,_that.body,_that.topic,_that.kind,_that.id,_that.specNote);case _:
  return null;

}
}

}

/// @nodoc


class _LinkedNote implements LinkedNote {
  const _LinkedNote({required this.path, required this.name, required this.body, this.topic, this.kind, this.id, this.specNote = false});
  

@override final  String path;
@override final  String name;
@override final  String body;
@override final  String? topic;
@override final  String? kind;
@override final  String? id;
@override@JsonKey() final  bool specNote;

/// Create a copy of LinkedNote
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LinkedNoteCopyWith<_LinkedNote> get copyWith => __$LinkedNoteCopyWithImpl<_LinkedNote>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _LinkedNote&&(identical(other.path, path) || other.path == path)&&(identical(other.name, name) || other.name == name)&&(identical(other.body, body) || other.body == body)&&(identical(other.topic, topic) || other.topic == topic)&&(identical(other.kind, kind) || other.kind == kind)&&(identical(other.id, id) || other.id == id)&&(identical(other.specNote, specNote) || other.specNote == specNote));
}


@override
int get hashCode {
    return Object.hash(runtimeType,path,name,body,topic,kind,id,specNote);
}

@override
String toString() {
    return 'LinkedNote(path: $path, name: $name, body: $body, topic: $topic, kind: $kind, id: $id, specNote: $specNote)';
}


}

/// @nodoc
abstract mixin class _$LinkedNoteCopyWith<$Res> implements $LinkedNoteCopyWith<$Res> {
  factory _$LinkedNoteCopyWith(_LinkedNote value, $Res Function(_LinkedNote) _then) = __$LinkedNoteCopyWithImpl;
@override @useResult
$Res call({
 String path, String name, String body, String? topic, String? kind, String? id, bool specNote
});




}
/// @nodoc
class __$LinkedNoteCopyWithImpl<$Res>
    implements _$LinkedNoteCopyWith<$Res> {
  __$LinkedNoteCopyWithImpl(this._self, this._then);

  final _LinkedNote _self;
  final $Res Function(_LinkedNote) _then;

/// Create a copy of LinkedNote
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? path = null,Object? name = null,Object? body = null,Object? topic = freezed,Object? kind = freezed,Object? id = freezed,Object? specNote = null,}) {
  return _then(_LinkedNote(
path: null == path ? _self.path : path // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,body: null == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String,topic: freezed == topic ? _self.topic : topic // ignore: cast_nullable_to_non_nullable
as String?,kind: freezed == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as String?,id: freezed == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String?,specNote: null == specNote ? _self.specNote : specNote // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

// dart format on
