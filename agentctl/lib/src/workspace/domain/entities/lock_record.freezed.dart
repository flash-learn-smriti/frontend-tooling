// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'lock_record.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$LockRecord {

 int get pid; DateTime get started;
/// Create a copy of LockRecord
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LockRecordCopyWith<LockRecord> get copyWith => _$LockRecordCopyWithImpl<LockRecord>(this as LockRecord, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as LockRecord;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LockRecord&&(identical(other.pid, _this.pid) || other.pid == _this.pid)&&(identical(other.started, _this.started) || other.started == _this.started));
}


@override
int get hashCode {
  final _this = this as LockRecord;
  return Object.hash(runtimeType,_this.pid,_this.started);
}

@override
String toString() {
  final _this = this as LockRecord;
  return 'LockRecord(pid: ${_this.pid}, started: ${_this.started})';
}


}

/// @nodoc
abstract mixin class $LockRecordCopyWith<$Res>  {
  factory $LockRecordCopyWith(LockRecord value, $Res Function(LockRecord) _then) = _$LockRecordCopyWithImpl;
@useResult
$Res call({
 int pid, DateTime started
});




}
/// @nodoc
class _$LockRecordCopyWithImpl<$Res>
    implements $LockRecordCopyWith<$Res> {
  _$LockRecordCopyWithImpl(this._self, this._then);

  final LockRecord _self;
  final $Res Function(LockRecord) _then;

/// Create a copy of LockRecord
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? pid = null,Object? started = null,}) {
  return _then(LockRecord(
pid: null == pid ? _self.pid : pid // ignore: cast_nullable_to_non_nullable
as int,started: null == started ? _self.started : started // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}

}


/// Adds pattern-matching-related methods to [LockRecord].
extension LockRecordPatterns on LockRecord {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LockRecord value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LockRecord() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LockRecord value)  $default,){
final _that = this;
switch (_that) {
case _LockRecord():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LockRecord value)?  $default,){
final _that = this;
switch (_that) {
case _LockRecord() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int pid,  DateTime started)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LockRecord() when $default != null:
return $default(_that.pid,_that.started);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int pid,  DateTime started)  $default,) {final _that = this;
switch (_that) {
case _LockRecord():
return $default(_that.pid,_that.started);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int pid,  DateTime started)?  $default,) {final _that = this;
switch (_that) {
case _LockRecord() when $default != null:
return $default(_that.pid,_that.started);case _:
  return null;

}
}

}

/// @nodoc


class _LockRecord extends LockRecord {
  const _LockRecord({required this.pid, required this.started}): super._();
  

@override final  int pid;
@override final  DateTime started;

/// Create a copy of LockRecord
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LockRecordCopyWith<_LockRecord> get copyWith => __$LockRecordCopyWithImpl<_LockRecord>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _LockRecord&&(identical(other.pid, pid) || other.pid == pid)&&(identical(other.started, started) || other.started == started));
}


@override
int get hashCode {
    return Object.hash(runtimeType,pid,started);
}

@override
String toString() {
    return 'LockRecord(pid: $pid, started: $started)';
}


}

/// @nodoc
abstract mixin class _$LockRecordCopyWith<$Res> implements $LockRecordCopyWith<$Res> {
  factory _$LockRecordCopyWith(_LockRecord value, $Res Function(_LockRecord) _then) = __$LockRecordCopyWithImpl;
@override @useResult
$Res call({
 int pid, DateTime started
});




}
/// @nodoc
class __$LockRecordCopyWithImpl<$Res>
    implements _$LockRecordCopyWith<$Res> {
  __$LockRecordCopyWithImpl(this._self, this._then);

  final _LockRecord _self;
  final $Res Function(_LockRecord) _then;

/// Create a copy of LockRecord
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? pid = null,Object? started = null,}) {
  return _then(_LockRecord(
pid: null == pid ? _self.pid : pid // ignore: cast_nullable_to_non_nullable
as int,started: null == started ? _self.started : started // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}


}

// dart format on
