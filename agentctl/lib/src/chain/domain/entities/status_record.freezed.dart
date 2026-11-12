// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'status_record.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$StatusRecord {

 int get pid; DateTime get since; DateTime get lastEvent; String? get chain; String? get key; String? get role; String? get model; String? get state; DateTime? get until;
/// Create a copy of StatusRecord
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$StatusRecordCopyWith<StatusRecord> get copyWith => _$StatusRecordCopyWithImpl<StatusRecord>(this as StatusRecord, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as StatusRecord;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is StatusRecord&&(identical(other.pid, _this.pid) || other.pid == _this.pid)&&(identical(other.since, _this.since) || other.since == _this.since)&&(identical(other.lastEvent, _this.lastEvent) || other.lastEvent == _this.lastEvent)&&(identical(other.chain, _this.chain) || other.chain == _this.chain)&&(identical(other.key, _this.key) || other.key == _this.key)&&(identical(other.role, _this.role) || other.role == _this.role)&&(identical(other.model, _this.model) || other.model == _this.model)&&(identical(other.state, _this.state) || other.state == _this.state)&&(identical(other.until, _this.until) || other.until == _this.until));
}


@override
int get hashCode {
  final _this = this as StatusRecord;
  return Object.hash(runtimeType,_this.pid,_this.since,_this.lastEvent,_this.chain,_this.key,_this.role,_this.model,_this.state,_this.until);
}

@override
String toString() {
  final _this = this as StatusRecord;
  return 'StatusRecord(pid: ${_this.pid}, since: ${_this.since}, lastEvent: ${_this.lastEvent}, chain: ${_this.chain}, key: ${_this.key}, role: ${_this.role}, model: ${_this.model}, state: ${_this.state}, until: ${_this.until})';
}


}

/// @nodoc
abstract mixin class $StatusRecordCopyWith<$Res>  {
  factory $StatusRecordCopyWith(StatusRecord value, $Res Function(StatusRecord) _then) = _$StatusRecordCopyWithImpl;
@useResult
$Res call({
 int pid, DateTime since, DateTime lastEvent, String? chain, String? key, String? role, String? model, String? state, DateTime? until
});




}
/// @nodoc
class _$StatusRecordCopyWithImpl<$Res>
    implements $StatusRecordCopyWith<$Res> {
  _$StatusRecordCopyWithImpl(this._self, this._then);

  final StatusRecord _self;
  final $Res Function(StatusRecord) _then;

/// Create a copy of StatusRecord
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? pid = null,Object? since = null,Object? lastEvent = null,Object? chain = freezed,Object? key = freezed,Object? role = freezed,Object? model = freezed,Object? state = freezed,Object? until = freezed,}) {
  return _then(StatusRecord(
pid: null == pid ? _self.pid : pid // ignore: cast_nullable_to_non_nullable
as int,since: null == since ? _self.since : since // ignore: cast_nullable_to_non_nullable
as DateTime,lastEvent: null == lastEvent ? _self.lastEvent : lastEvent // ignore: cast_nullable_to_non_nullable
as DateTime,chain: freezed == chain ? _self.chain : chain // ignore: cast_nullable_to_non_nullable
as String?,key: freezed == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String?,role: freezed == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as String?,model: freezed == model ? _self.model : model // ignore: cast_nullable_to_non_nullable
as String?,state: freezed == state ? _self.state : state // ignore: cast_nullable_to_non_nullable
as String?,until: freezed == until ? _self.until : until // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [StatusRecord].
extension StatusRecordPatterns on StatusRecord {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _StatusRecord value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _StatusRecord() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _StatusRecord value)  $default,){
final _that = this;
switch (_that) {
case _StatusRecord():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _StatusRecord value)?  $default,){
final _that = this;
switch (_that) {
case _StatusRecord() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int pid,  DateTime since,  DateTime lastEvent,  String? chain,  String? key,  String? role,  String? model,  String? state,  DateTime? until)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _StatusRecord() when $default != null:
return $default(_that.pid,_that.since,_that.lastEvent,_that.chain,_that.key,_that.role,_that.model,_that.state,_that.until);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int pid,  DateTime since,  DateTime lastEvent,  String? chain,  String? key,  String? role,  String? model,  String? state,  DateTime? until)  $default,) {final _that = this;
switch (_that) {
case _StatusRecord():
return $default(_that.pid,_that.since,_that.lastEvent,_that.chain,_that.key,_that.role,_that.model,_that.state,_that.until);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int pid,  DateTime since,  DateTime lastEvent,  String? chain,  String? key,  String? role,  String? model,  String? state,  DateTime? until)?  $default,) {final _that = this;
switch (_that) {
case _StatusRecord() when $default != null:
return $default(_that.pid,_that.since,_that.lastEvent,_that.chain,_that.key,_that.role,_that.model,_that.state,_that.until);case _:
  return null;

}
}

}

/// @nodoc


class _StatusRecord extends StatusRecord {
  const _StatusRecord({required this.pid, required this.since, required this.lastEvent, this.chain, this.key, this.role, this.model, this.state, this.until}): super._();
  

@override final  int pid;
@override final  DateTime since;
@override final  DateTime lastEvent;
@override final  String? chain;
@override final  String? key;
@override final  String? role;
@override final  String? model;
@override final  String? state;
@override final  DateTime? until;

/// Create a copy of StatusRecord
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$StatusRecordCopyWith<_StatusRecord> get copyWith => __$StatusRecordCopyWithImpl<_StatusRecord>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _StatusRecord&&(identical(other.pid, pid) || other.pid == pid)&&(identical(other.since, since) || other.since == since)&&(identical(other.lastEvent, lastEvent) || other.lastEvent == lastEvent)&&(identical(other.chain, chain) || other.chain == chain)&&(identical(other.key, key) || other.key == key)&&(identical(other.role, role) || other.role == role)&&(identical(other.model, model) || other.model == model)&&(identical(other.state, state) || other.state == state)&&(identical(other.until, until) || other.until == until));
}


@override
int get hashCode {
    return Object.hash(runtimeType,pid,since,lastEvent,chain,key,role,model,state,until);
}

@override
String toString() {
    return 'StatusRecord(pid: $pid, since: $since, lastEvent: $lastEvent, chain: $chain, key: $key, role: $role, model: $model, state: $state, until: $until)';
}


}

/// @nodoc
abstract mixin class _$StatusRecordCopyWith<$Res> implements $StatusRecordCopyWith<$Res> {
  factory _$StatusRecordCopyWith(_StatusRecord value, $Res Function(_StatusRecord) _then) = __$StatusRecordCopyWithImpl;
@override @useResult
$Res call({
 int pid, DateTime since, DateTime lastEvent, String? chain, String? key, String? role, String? model, String? state, DateTime? until
});




}
/// @nodoc
class __$StatusRecordCopyWithImpl<$Res>
    implements _$StatusRecordCopyWith<$Res> {
  __$StatusRecordCopyWithImpl(this._self, this._then);

  final _StatusRecord _self;
  final $Res Function(_StatusRecord) _then;

/// Create a copy of StatusRecord
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? pid = null,Object? since = null,Object? lastEvent = null,Object? chain = freezed,Object? key = freezed,Object? role = freezed,Object? model = freezed,Object? state = freezed,Object? until = freezed,}) {
  return _then(_StatusRecord(
pid: null == pid ? _self.pid : pid // ignore: cast_nullable_to_non_nullable
as int,since: null == since ? _self.since : since // ignore: cast_nullable_to_non_nullable
as DateTime,lastEvent: null == lastEvent ? _self.lastEvent : lastEvent // ignore: cast_nullable_to_non_nullable
as DateTime,chain: freezed == chain ? _self.chain : chain // ignore: cast_nullable_to_non_nullable
as String?,key: freezed == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String?,role: freezed == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as String?,model: freezed == model ? _self.model : model // ignore: cast_nullable_to_non_nullable
as String?,state: freezed == state ? _self.state : state // ignore: cast_nullable_to_non_nullable
as String?,until: freezed == until ? _self.until : until // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

// dart format on
