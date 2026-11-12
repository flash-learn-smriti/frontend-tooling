// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'milestone_dto.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$MilestoneDto {

 int get number; String get title; String get description; String get state;@JsonKey(name: 'due_on') String? get dueOn;
/// Create a copy of MilestoneDto
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MilestoneDtoCopyWith<MilestoneDto> get copyWith => _$MilestoneDtoCopyWithImpl<MilestoneDto>(this as MilestoneDto, _$identity);

  /// Serializes this MilestoneDto to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as MilestoneDto;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is MilestoneDto&&(identical(other.number, _this.number) || other.number == _this.number)&&(identical(other.title, _this.title) || other.title == _this.title)&&(identical(other.description, _this.description) || other.description == _this.description)&&(identical(other.state, _this.state) || other.state == _this.state)&&(identical(other.dueOn, _this.dueOn) || other.dueOn == _this.dueOn));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as MilestoneDto;
  return Object.hash(runtimeType,_this.number,_this.title,_this.description,_this.state,_this.dueOn);
}

@override
String toString() {
  final _this = this as MilestoneDto;
  return 'MilestoneDto(number: ${_this.number}, title: ${_this.title}, description: ${_this.description}, state: ${_this.state}, dueOn: ${_this.dueOn})';
}


}

/// @nodoc
abstract mixin class $MilestoneDtoCopyWith<$Res>  {
  factory $MilestoneDtoCopyWith(MilestoneDto value, $Res Function(MilestoneDto) _then) = _$MilestoneDtoCopyWithImpl;
@useResult
$Res call({
 int number, String title, String description, String state,@JsonKey(name: 'due_on') String? dueOn
});




}
/// @nodoc
class _$MilestoneDtoCopyWithImpl<$Res>
    implements $MilestoneDtoCopyWith<$Res> {
  _$MilestoneDtoCopyWithImpl(this._self, this._then);

  final MilestoneDto _self;
  final $Res Function(MilestoneDto) _then;

/// Create a copy of MilestoneDto
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? number = null,Object? title = null,Object? description = null,Object? state = null,Object? dueOn = freezed,}) {
  return _then(MilestoneDto(
number: null == number ? _self.number : number // ignore: cast_nullable_to_non_nullable
as int,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,description: null == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String,state: null == state ? _self.state : state // ignore: cast_nullable_to_non_nullable
as String,dueOn: freezed == dueOn ? _self.dueOn : dueOn // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [MilestoneDto].
extension MilestoneDtoPatterns on MilestoneDto {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _MilestoneDto value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _MilestoneDto() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _MilestoneDto value)  $default,){
final _that = this;
switch (_that) {
case _MilestoneDto():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _MilestoneDto value)?  $default,){
final _that = this;
switch (_that) {
case _MilestoneDto() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int number,  String title,  String description,  String state, @JsonKey(name: 'due_on')  String? dueOn)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _MilestoneDto() when $default != null:
return $default(_that.number,_that.title,_that.description,_that.state,_that.dueOn);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int number,  String title,  String description,  String state, @JsonKey(name: 'due_on')  String? dueOn)  $default,) {final _that = this;
switch (_that) {
case _MilestoneDto():
return $default(_that.number,_that.title,_that.description,_that.state,_that.dueOn);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int number,  String title,  String description,  String state, @JsonKey(name: 'due_on')  String? dueOn)?  $default,) {final _that = this;
switch (_that) {
case _MilestoneDto() when $default != null:
return $default(_that.number,_that.title,_that.description,_that.state,_that.dueOn);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _MilestoneDto extends MilestoneDto {
  const _MilestoneDto({required this.number, required this.title, this.description = '', this.state = 'open', @JsonKey(name: 'due_on') this.dueOn}): super._();
  factory _MilestoneDto.fromJson(Map<String, dynamic> json) => _$MilestoneDtoFromJson(json);

@override final  int number;
@override final  String title;
@override@JsonKey() final  String description;
@override@JsonKey() final  String state;
@override@JsonKey(name: 'due_on') final  String? dueOn;

/// Create a copy of MilestoneDto
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$MilestoneDtoCopyWith<_MilestoneDto> get copyWith => __$MilestoneDtoCopyWithImpl<_MilestoneDto>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$MilestoneDtoToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _MilestoneDto&&(identical(other.number, number) || other.number == number)&&(identical(other.title, title) || other.title == title)&&(identical(other.description, description) || other.description == description)&&(identical(other.state, state) || other.state == state)&&(identical(other.dueOn, dueOn) || other.dueOn == dueOn));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,number,title,description,state,dueOn);
}

@override
String toString() {
    return 'MilestoneDto(number: $number, title: $title, description: $description, state: $state, dueOn: $dueOn)';
}


}

/// @nodoc
abstract mixin class _$MilestoneDtoCopyWith<$Res> implements $MilestoneDtoCopyWith<$Res> {
  factory _$MilestoneDtoCopyWith(_MilestoneDto value, $Res Function(_MilestoneDto) _then) = __$MilestoneDtoCopyWithImpl;
@override @useResult
$Res call({
 int number, String title, String description, String state,@JsonKey(name: 'due_on') String? dueOn
});




}
/// @nodoc
class __$MilestoneDtoCopyWithImpl<$Res>
    implements _$MilestoneDtoCopyWith<$Res> {
  __$MilestoneDtoCopyWithImpl(this._self, this._then);

  final _MilestoneDto _self;
  final $Res Function(_MilestoneDto) _then;

/// Create a copy of MilestoneDto
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? number = null,Object? title = null,Object? description = null,Object? state = null,Object? dueOn = freezed,}) {
  return _then(_MilestoneDto(
number: null == number ? _self.number : number // ignore: cast_nullable_to_non_nullable
as int,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,description: null == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String,state: null == state ? _self.state : state // ignore: cast_nullable_to_non_nullable
as String,dueOn: freezed == dueOn ? _self.dueOn : dueOn // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

// dart format on
