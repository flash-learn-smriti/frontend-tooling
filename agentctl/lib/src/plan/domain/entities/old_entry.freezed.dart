// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'old_entry.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$OldEntry {

 String get id; String? get topic; String get text; int get start; int get end;
/// Create a copy of OldEntry
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$OldEntryCopyWith<OldEntry> get copyWith => _$OldEntryCopyWithImpl<OldEntry>(this as OldEntry, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as OldEntry;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is OldEntry&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.topic, _this.topic) || other.topic == _this.topic)&&(identical(other.text, _this.text) || other.text == _this.text)&&(identical(other.start, _this.start) || other.start == _this.start)&&(identical(other.end, _this.end) || other.end == _this.end));
}


@override
int get hashCode {
  final _this = this as OldEntry;
  return Object.hash(runtimeType,_this.id,_this.topic,_this.text,_this.start,_this.end);
}

@override
String toString() {
  final _this = this as OldEntry;
  return 'OldEntry(id: ${_this.id}, topic: ${_this.topic}, text: ${_this.text}, start: ${_this.start}, end: ${_this.end})';
}


}

/// @nodoc
abstract mixin class $OldEntryCopyWith<$Res>  {
  factory $OldEntryCopyWith(OldEntry value, $Res Function(OldEntry) _then) = _$OldEntryCopyWithImpl;
@useResult
$Res call({
 String id, String? topic, String text, int start, int end
});




}
/// @nodoc
class _$OldEntryCopyWithImpl<$Res>
    implements $OldEntryCopyWith<$Res> {
  _$OldEntryCopyWithImpl(this._self, this._then);

  final OldEntry _self;
  final $Res Function(OldEntry) _then;

/// Create a copy of OldEntry
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? topic = freezed,Object? text = null,Object? start = null,Object? end = null,}) {
  return _then(OldEntry(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,topic: freezed == topic ? _self.topic : topic // ignore: cast_nullable_to_non_nullable
as String?,text: null == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String,start: null == start ? _self.start : start // ignore: cast_nullable_to_non_nullable
as int,end: null == end ? _self.end : end // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [OldEntry].
extension OldEntryPatterns on OldEntry {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _OldEntry value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _OldEntry() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _OldEntry value)  $default,){
final _that = this;
switch (_that) {
case _OldEntry():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _OldEntry value)?  $default,){
final _that = this;
switch (_that) {
case _OldEntry() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String? topic,  String text,  int start,  int end)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _OldEntry() when $default != null:
return $default(_that.id,_that.topic,_that.text,_that.start,_that.end);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String? topic,  String text,  int start,  int end)  $default,) {final _that = this;
switch (_that) {
case _OldEntry():
return $default(_that.id,_that.topic,_that.text,_that.start,_that.end);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String? topic,  String text,  int start,  int end)?  $default,) {final _that = this;
switch (_that) {
case _OldEntry() when $default != null:
return $default(_that.id,_that.topic,_that.text,_that.start,_that.end);case _:
  return null;

}
}

}

/// @nodoc


class _OldEntry implements OldEntry {
  const _OldEntry({required this.id, this.topic, required this.text, required this.start, required this.end});
  

@override final  String id;
@override final  String? topic;
@override final  String text;
@override final  int start;
@override final  int end;

/// Create a copy of OldEntry
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$OldEntryCopyWith<_OldEntry> get copyWith => __$OldEntryCopyWithImpl<_OldEntry>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _OldEntry&&(identical(other.id, id) || other.id == id)&&(identical(other.topic, topic) || other.topic == topic)&&(identical(other.text, text) || other.text == text)&&(identical(other.start, start) || other.start == start)&&(identical(other.end, end) || other.end == end));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,topic,text,start,end);
}

@override
String toString() {
    return 'OldEntry(id: $id, topic: $topic, text: $text, start: $start, end: $end)';
}


}

/// @nodoc
abstract mixin class _$OldEntryCopyWith<$Res> implements $OldEntryCopyWith<$Res> {
  factory _$OldEntryCopyWith(_OldEntry value, $Res Function(_OldEntry) _then) = __$OldEntryCopyWithImpl;
@override @useResult
$Res call({
 String id, String? topic, String text, int start, int end
});




}
/// @nodoc
class __$OldEntryCopyWithImpl<$Res>
    implements _$OldEntryCopyWith<$Res> {
  __$OldEntryCopyWithImpl(this._self, this._then);

  final _OldEntry _self;
  final $Res Function(_OldEntry) _then;

/// Create a copy of OldEntry
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? topic = freezed,Object? text = null,Object? start = null,Object? end = null,}) {
  return _then(_OldEntry(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,topic: freezed == topic ? _self.topic : topic // ignore: cast_nullable_to_non_nullable
as String?,text: null == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String,start: null == start ? _self.start : start // ignore: cast_nullable_to_non_nullable
as int,end: null == end ? _self.end : end // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

// dart format on
