// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'migrated_note.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$MigratedNote {

 OldEntry get entry; String get name; String get title; String get content;
/// Create a copy of MigratedNote
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MigratedNoteCopyWith<MigratedNote> get copyWith => _$MigratedNoteCopyWithImpl<MigratedNote>(this as MigratedNote, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as MigratedNote;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is MigratedNote&&(identical(other.entry, _this.entry) || other.entry == _this.entry)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.title, _this.title) || other.title == _this.title)&&(identical(other.content, _this.content) || other.content == _this.content));
}


@override
int get hashCode {
  final _this = this as MigratedNote;
  return Object.hash(runtimeType,_this.entry,_this.name,_this.title,_this.content);
}

@override
String toString() {
  final _this = this as MigratedNote;
  return 'MigratedNote(entry: ${_this.entry}, name: ${_this.name}, title: ${_this.title}, content: ${_this.content})';
}


}

/// @nodoc
abstract mixin class $MigratedNoteCopyWith<$Res>  {
  factory $MigratedNoteCopyWith(MigratedNote value, $Res Function(MigratedNote) _then) = _$MigratedNoteCopyWithImpl;
@useResult
$Res call({
 OldEntry entry, String name, String title, String content
});


$OldEntryCopyWith<$Res> get entry;

}
/// @nodoc
class _$MigratedNoteCopyWithImpl<$Res>
    implements $MigratedNoteCopyWith<$Res> {
  _$MigratedNoteCopyWithImpl(this._self, this._then);

  final MigratedNote _self;
  final $Res Function(MigratedNote) _then;

/// Create a copy of MigratedNote
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? entry = null,Object? name = null,Object? title = null,Object? content = null,}) {
  return _then(MigratedNote(
entry: null == entry ? _self.entry : entry // ignore: cast_nullable_to_non_nullable
as OldEntry,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,content: null == content ? _self.content : content // ignore: cast_nullable_to_non_nullable
as String,
  ));
}
/// Create a copy of MigratedNote
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$OldEntryCopyWith<$Res> get entry {
  
  return $OldEntryCopyWith<$Res>(_self.entry, (value) {
    return _then(_self.copyWith(entry: value));
  });
}
}


/// Adds pattern-matching-related methods to [MigratedNote].
extension MigratedNotePatterns on MigratedNote {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _MigratedNote value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _MigratedNote() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _MigratedNote value)  $default,){
final _that = this;
switch (_that) {
case _MigratedNote():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _MigratedNote value)?  $default,){
final _that = this;
switch (_that) {
case _MigratedNote() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( OldEntry entry,  String name,  String title,  String content)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _MigratedNote() when $default != null:
return $default(_that.entry,_that.name,_that.title,_that.content);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( OldEntry entry,  String name,  String title,  String content)  $default,) {final _that = this;
switch (_that) {
case _MigratedNote():
return $default(_that.entry,_that.name,_that.title,_that.content);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( OldEntry entry,  String name,  String title,  String content)?  $default,) {final _that = this;
switch (_that) {
case _MigratedNote() when $default != null:
return $default(_that.entry,_that.name,_that.title,_that.content);case _:
  return null;

}
}

}

/// @nodoc


class _MigratedNote implements MigratedNote {
  const _MigratedNote({required this.entry, required this.name, required this.title, required this.content});
  

@override final  OldEntry entry;
@override final  String name;
@override final  String title;
@override final  String content;

/// Create a copy of MigratedNote
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$MigratedNoteCopyWith<_MigratedNote> get copyWith => __$MigratedNoteCopyWithImpl<_MigratedNote>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _MigratedNote&&(identical(other.entry, entry) || other.entry == entry)&&(identical(other.name, name) || other.name == name)&&(identical(other.title, title) || other.title == title)&&(identical(other.content, content) || other.content == content));
}


@override
int get hashCode {
    return Object.hash(runtimeType,entry,name,title,content);
}

@override
String toString() {
    return 'MigratedNote(entry: $entry, name: $name, title: $title, content: $content)';
}


}

/// @nodoc
abstract mixin class _$MigratedNoteCopyWith<$Res> implements $MigratedNoteCopyWith<$Res> {
  factory _$MigratedNoteCopyWith(_MigratedNote value, $Res Function(_MigratedNote) _then) = __$MigratedNoteCopyWithImpl;
@override @useResult
$Res call({
 OldEntry entry, String name, String title, String content
});


@override $OldEntryCopyWith<$Res> get entry;

}
/// @nodoc
class __$MigratedNoteCopyWithImpl<$Res>
    implements _$MigratedNoteCopyWith<$Res> {
  __$MigratedNoteCopyWithImpl(this._self, this._then);

  final _MigratedNote _self;
  final $Res Function(_MigratedNote) _then;

/// Create a copy of MigratedNote
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? entry = null,Object? name = null,Object? title = null,Object? content = null,}) {
  return _then(_MigratedNote(
entry: null == entry ? _self.entry : entry // ignore: cast_nullable_to_non_nullable
as OldEntry,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,content: null == content ? _self.content : content // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

/// Create a copy of MigratedNote
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$OldEntryCopyWith<$Res> get entry {
  
  return $OldEntryCopyWith<$Res>(_self.entry, (value) {
    return _then(_self.copyWith(entry: value));
  });
}
}

// dart format on
