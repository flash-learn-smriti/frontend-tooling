// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'result.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$GateResult {

 String get gate; bool get ok; String get summary; Map<String, Object?> get data; Map<String, Object?> get details;
/// Create a copy of GateResult
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$GateResultCopyWith<GateResult> get copyWith => _$GateResultCopyWithImpl<GateResult>(this as GateResult, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as GateResult;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is GateResult&&(identical(other.gate, _this.gate) || other.gate == _this.gate)&&(identical(other.ok, _this.ok) || other.ok == _this.ok)&&(identical(other.summary, _this.summary) || other.summary == _this.summary)&&const DeepCollectionEquality().equals(other.data, _this.data)&&const DeepCollectionEquality().equals(other.details, _this.details));
}


@override
int get hashCode {
  final _this = this as GateResult;
  return Object.hash(runtimeType,_this.gate,_this.ok,_this.summary,const DeepCollectionEquality().hash(_this.data),const DeepCollectionEquality().hash(_this.details));
}

@override
String toString() {
  final _this = this as GateResult;
  return 'GateResult(gate: ${_this.gate}, ok: ${_this.ok}, summary: ${_this.summary}, data: ${_this.data}, details: ${_this.details})';
}


}

/// @nodoc
abstract mixin class $GateResultCopyWith<$Res>  {
  factory $GateResultCopyWith(GateResult value, $Res Function(GateResult) _then) = _$GateResultCopyWithImpl;
@useResult
$Res call({
 String gate, bool ok, String summary, Map<String, Object?> data, Map<String, Object?> details
});




}
/// @nodoc
class _$GateResultCopyWithImpl<$Res>
    implements $GateResultCopyWith<$Res> {
  _$GateResultCopyWithImpl(this._self, this._then);

  final GateResult _self;
  final $Res Function(GateResult) _then;

/// Create a copy of GateResult
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? gate = null,Object? ok = null,Object? summary = null,Object? data = null,Object? details = null,}) {
  return _then(GateResult(
null == gate ? _self.gate : gate // ignore: cast_nullable_to_non_nullable
as String,ok: null == ok ? _self.ok : ok // ignore: cast_nullable_to_non_nullable
as bool,summary: null == summary ? _self.summary : summary // ignore: cast_nullable_to_non_nullable
as String,data: freezed == data ? _self.data! : data // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>?,details: freezed == details ? _self.details! : details // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>?,
  ));
}

}



/// @nodoc


class _GateResult extends GateResult {
  const _GateResult(this.gate, {required this.ok, required this.summary, required  Map<String, Object?> data, required  Map<String, Object?> details}): _data = data,_details = details,super._();
  

@override final  String gate;
@override final  bool ok;
@override final  String summary;
 final  Map<String, Object?> _data;
@override Map<String, Object?> get data {
  if (_data is EqualUnmodifiableMapView) return _data;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_data);
}

 final  Map<String, Object?> _details;
@override Map<String, Object?> get details {
  if (_details is EqualUnmodifiableMapView) return _details;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_details);
}


/// Create a copy of GateResult
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$GateResultCopyWith<_GateResult> get copyWith => __$GateResultCopyWithImpl<_GateResult>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _GateResult&&(identical(other.gate, gate) || other.gate == gate)&&(identical(other.ok, ok) || other.ok == ok)&&(identical(other.summary, summary) || other.summary == summary)&&const DeepCollectionEquality().equals(other.data, _data)&&const DeepCollectionEquality().equals(other.details, _details));
}


@override
int get hashCode {
    return Object.hash(runtimeType,gate,ok,summary,const DeepCollectionEquality().hash(_data),const DeepCollectionEquality().hash(_details));
}

@override
String toString() {
    return 'GateResult._of(gate: $gate, ok: $ok, summary: $summary, data: $data, details: $details)';
}


}

/// @nodoc
abstract mixin class _$GateResultCopyWith<$Res> implements $GateResultCopyWith<$Res> {
  factory _$GateResultCopyWith(_GateResult value, $Res Function(_GateResult) _then) = __$GateResultCopyWithImpl;
@override @useResult
$Res call({
 String gate, bool ok, String summary, Map<String, Object?> data, Map<String, Object?> details
});




}
/// @nodoc
class __$GateResultCopyWithImpl<$Res>
    implements _$GateResultCopyWith<$Res> {
  __$GateResultCopyWithImpl(this._self, this._then);

  final _GateResult _self;
  final $Res Function(_GateResult) _then;

/// Create a copy of GateResult
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? gate = null,Object? ok = null,Object? summary = null,Object? data = null,Object? details = null,}) {
  return _then(_GateResult(
null == gate ? _self.gate : gate // ignore: cast_nullable_to_non_nullable
as String,ok: null == ok ? _self.ok : ok // ignore: cast_nullable_to_non_nullable
as bool,summary: null == summary ? _self.summary : summary // ignore: cast_nullable_to_non_nullable
as String,data: null == data ? _self._data : data // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>,details: null == details ? _self._details : details // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>,
  ));
}


}

// dart format on
