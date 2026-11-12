// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'halt_memory.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$HaltRecord {

/// The unit of work last started.
 String get key;/// What the halt named: the ladder's unit for a spent ladder.
 String get where; String get reason; String get head; String get tree; String get plan; String get report;/// The halted unit climbed its whole ladder on this tree.
 bool get exhausted;/// A gate's verdict caused the halt, so a human may replace it
/// ([GateOverride]).
 bool get overridable;
/// Create a copy of HaltRecord
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$HaltRecordCopyWith<HaltRecord> get copyWith => _$HaltRecordCopyWithImpl<HaltRecord>(this as HaltRecord, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as HaltRecord;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is HaltRecord&&(identical(other.key, _this.key) || other.key == _this.key)&&(identical(other.where, _this.where) || other.where == _this.where)&&(identical(other.reason, _this.reason) || other.reason == _this.reason)&&(identical(other.head, _this.head) || other.head == _this.head)&&(identical(other.tree, _this.tree) || other.tree == _this.tree)&&(identical(other.plan, _this.plan) || other.plan == _this.plan)&&(identical(other.report, _this.report) || other.report == _this.report)&&(identical(other.exhausted, _this.exhausted) || other.exhausted == _this.exhausted)&&(identical(other.overridable, _this.overridable) || other.overridable == _this.overridable));
}


@override
int get hashCode {
  final _this = this as HaltRecord;
  return Object.hash(runtimeType,_this.key,_this.where,_this.reason,_this.head,_this.tree,_this.plan,_this.report,_this.exhausted,_this.overridable);
}

@override
String toString() {
  final _this = this as HaltRecord;
  return 'HaltRecord(key: ${_this.key}, where: ${_this.where}, reason: ${_this.reason}, head: ${_this.head}, tree: ${_this.tree}, plan: ${_this.plan}, report: ${_this.report}, exhausted: ${_this.exhausted}, overridable: ${_this.overridable})';
}


}

/// @nodoc
abstract mixin class $HaltRecordCopyWith<$Res>  {
  factory $HaltRecordCopyWith(HaltRecord value, $Res Function(HaltRecord) _then) = _$HaltRecordCopyWithImpl;
@useResult
$Res call({
 String key, String where, String reason, String head, String tree, String plan, String report, bool exhausted, bool overridable
});




}
/// @nodoc
class _$HaltRecordCopyWithImpl<$Res>
    implements $HaltRecordCopyWith<$Res> {
  _$HaltRecordCopyWithImpl(this._self, this._then);

  final HaltRecord _self;
  final $Res Function(HaltRecord) _then;

/// Create a copy of HaltRecord
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? key = null,Object? where = null,Object? reason = null,Object? head = null,Object? tree = null,Object? plan = null,Object? report = null,Object? exhausted = null,Object? overridable = null,}) {
  return _then(HaltRecord(
key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,where: null == where ? _self.where : where // ignore: cast_nullable_to_non_nullable
as String,reason: null == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String,head: null == head ? _self.head : head // ignore: cast_nullable_to_non_nullable
as String,tree: null == tree ? _self.tree : tree // ignore: cast_nullable_to_non_nullable
as String,plan: null == plan ? _self.plan : plan // ignore: cast_nullable_to_non_nullable
as String,report: null == report ? _self.report : report // ignore: cast_nullable_to_non_nullable
as String,exhausted: null == exhausted ? _self.exhausted : exhausted // ignore: cast_nullable_to_non_nullable
as bool,overridable: null == overridable ? _self.overridable : overridable // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [HaltRecord].
extension HaltRecordPatterns on HaltRecord {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _HaltRecord value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _HaltRecord() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _HaltRecord value)  $default,){
final _that = this;
switch (_that) {
case _HaltRecord():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _HaltRecord value)?  $default,){
final _that = this;
switch (_that) {
case _HaltRecord() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String key,  String where,  String reason,  String head,  String tree,  String plan,  String report,  bool exhausted,  bool overridable)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _HaltRecord() when $default != null:
return $default(_that.key,_that.where,_that.reason,_that.head,_that.tree,_that.plan,_that.report,_that.exhausted,_that.overridable);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String key,  String where,  String reason,  String head,  String tree,  String plan,  String report,  bool exhausted,  bool overridable)  $default,) {final _that = this;
switch (_that) {
case _HaltRecord():
return $default(_that.key,_that.where,_that.reason,_that.head,_that.tree,_that.plan,_that.report,_that.exhausted,_that.overridable);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String key,  String where,  String reason,  String head,  String tree,  String plan,  String report,  bool exhausted,  bool overridable)?  $default,) {final _that = this;
switch (_that) {
case _HaltRecord() when $default != null:
return $default(_that.key,_that.where,_that.reason,_that.head,_that.tree,_that.plan,_that.report,_that.exhausted,_that.overridable);case _:
  return null;

}
}

}

/// @nodoc


class _HaltRecord extends HaltRecord {
  const _HaltRecord({required this.key, required this.where, required this.reason, required this.head, required this.tree, required this.plan, required this.report, required this.exhausted, this.overridable = false}): super._();
  

/// The unit of work last started.
@override final  String key;
/// What the halt named: the ladder's unit for a spent ladder.
@override final  String where;
@override final  String reason;
@override final  String head;
@override final  String tree;
@override final  String plan;
@override final  String report;
/// The halted unit climbed its whole ladder on this tree.
@override final  bool exhausted;
/// A gate's verdict caused the halt, so a human may replace it
/// ([GateOverride]).
@override@JsonKey() final  bool overridable;

/// Create a copy of HaltRecord
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$HaltRecordCopyWith<_HaltRecord> get copyWith => __$HaltRecordCopyWithImpl<_HaltRecord>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _HaltRecord&&(identical(other.key, key) || other.key == key)&&(identical(other.where, where) || other.where == where)&&(identical(other.reason, reason) || other.reason == reason)&&(identical(other.head, head) || other.head == head)&&(identical(other.tree, tree) || other.tree == tree)&&(identical(other.plan, plan) || other.plan == plan)&&(identical(other.report, report) || other.report == report)&&(identical(other.exhausted, exhausted) || other.exhausted == exhausted)&&(identical(other.overridable, overridable) || other.overridable == overridable));
}


@override
int get hashCode {
    return Object.hash(runtimeType,key,where,reason,head,tree,plan,report,exhausted,overridable);
}

@override
String toString() {
    return 'HaltRecord(key: $key, where: $where, reason: $reason, head: $head, tree: $tree, plan: $plan, report: $report, exhausted: $exhausted, overridable: $overridable)';
}


}

/// @nodoc
abstract mixin class _$HaltRecordCopyWith<$Res> implements $HaltRecordCopyWith<$Res> {
  factory _$HaltRecordCopyWith(_HaltRecord value, $Res Function(_HaltRecord) _then) = __$HaltRecordCopyWithImpl;
@override @useResult
$Res call({
 String key, String where, String reason, String head, String tree, String plan, String report, bool exhausted, bool overridable
});




}
/// @nodoc
class __$HaltRecordCopyWithImpl<$Res>
    implements _$HaltRecordCopyWith<$Res> {
  __$HaltRecordCopyWithImpl(this._self, this._then);

  final _HaltRecord _self;
  final $Res Function(_HaltRecord) _then;

/// Create a copy of HaltRecord
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? key = null,Object? where = null,Object? reason = null,Object? head = null,Object? tree = null,Object? plan = null,Object? report = null,Object? exhausted = null,Object? overridable = null,}) {
  return _then(_HaltRecord(
key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,where: null == where ? _self.where : where // ignore: cast_nullable_to_non_nullable
as String,reason: null == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String,head: null == head ? _self.head : head // ignore: cast_nullable_to_non_nullable
as String,tree: null == tree ? _self.tree : tree // ignore: cast_nullable_to_non_nullable
as String,plan: null == plan ? _self.plan : plan // ignore: cast_nullable_to_non_nullable
as String,report: null == report ? _self.report : report // ignore: cast_nullable_to_non_nullable
as String,exhausted: null == exhausted ? _self.exhausted : exhausted // ignore: cast_nullable_to_non_nullable
as bool,overridable: null == overridable ? _self.overridable : overridable // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

// dart format on
