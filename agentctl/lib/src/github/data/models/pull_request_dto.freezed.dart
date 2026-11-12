// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'pull_request_dto.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$PullRequestDto {

 int get number; String get url; String get state; bool get isDraft; String get baseRefName; String get headRefName; String get headRefOid; String get body; List<Map<String, Object?>> get closingIssuesReferences;
/// Create a copy of PullRequestDto
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PullRequestDtoCopyWith<PullRequestDto> get copyWith => _$PullRequestDtoCopyWithImpl<PullRequestDto>(this as PullRequestDto, _$identity);

  /// Serializes this PullRequestDto to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as PullRequestDto;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PullRequestDto&&(identical(other.number, _this.number) || other.number == _this.number)&&(identical(other.url, _this.url) || other.url == _this.url)&&(identical(other.state, _this.state) || other.state == _this.state)&&(identical(other.isDraft, _this.isDraft) || other.isDraft == _this.isDraft)&&(identical(other.baseRefName, _this.baseRefName) || other.baseRefName == _this.baseRefName)&&(identical(other.headRefName, _this.headRefName) || other.headRefName == _this.headRefName)&&(identical(other.headRefOid, _this.headRefOid) || other.headRefOid == _this.headRefOid)&&(identical(other.body, _this.body) || other.body == _this.body)&&const DeepCollectionEquality().equals(other.closingIssuesReferences, _this.closingIssuesReferences));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as PullRequestDto;
  return Object.hash(runtimeType,_this.number,_this.url,_this.state,_this.isDraft,_this.baseRefName,_this.headRefName,_this.headRefOid,_this.body,const DeepCollectionEquality().hash(_this.closingIssuesReferences));
}

@override
String toString() {
  final _this = this as PullRequestDto;
  return 'PullRequestDto(number: ${_this.number}, url: ${_this.url}, state: ${_this.state}, isDraft: ${_this.isDraft}, baseRefName: ${_this.baseRefName}, headRefName: ${_this.headRefName}, headRefOid: ${_this.headRefOid}, body: ${_this.body}, closingIssuesReferences: ${_this.closingIssuesReferences})';
}


}

/// @nodoc
abstract mixin class $PullRequestDtoCopyWith<$Res>  {
  factory $PullRequestDtoCopyWith(PullRequestDto value, $Res Function(PullRequestDto) _then) = _$PullRequestDtoCopyWithImpl;
@useResult
$Res call({
 int number, String url, String state, bool isDraft, String baseRefName, String headRefName, String headRefOid, String body, List<Map<String, Object?>> closingIssuesReferences
});




}
/// @nodoc
class _$PullRequestDtoCopyWithImpl<$Res>
    implements $PullRequestDtoCopyWith<$Res> {
  _$PullRequestDtoCopyWithImpl(this._self, this._then);

  final PullRequestDto _self;
  final $Res Function(PullRequestDto) _then;

/// Create a copy of PullRequestDto
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? number = null,Object? url = null,Object? state = null,Object? isDraft = null,Object? baseRefName = null,Object? headRefName = null,Object? headRefOid = null,Object? body = null,Object? closingIssuesReferences = null,}) {
  return _then(PullRequestDto(
number: null == number ? _self.number : number // ignore: cast_nullable_to_non_nullable
as int,url: null == url ? _self.url : url // ignore: cast_nullable_to_non_nullable
as String,state: null == state ? _self.state : state // ignore: cast_nullable_to_non_nullable
as String,isDraft: null == isDraft ? _self.isDraft : isDraft // ignore: cast_nullable_to_non_nullable
as bool,baseRefName: null == baseRefName ? _self.baseRefName : baseRefName // ignore: cast_nullable_to_non_nullable
as String,headRefName: null == headRefName ? _self.headRefName : headRefName // ignore: cast_nullable_to_non_nullable
as String,headRefOid: null == headRefOid ? _self.headRefOid : headRefOid // ignore: cast_nullable_to_non_nullable
as String,body: null == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String,closingIssuesReferences: null == closingIssuesReferences ? _self.closingIssuesReferences : closingIssuesReferences // ignore: cast_nullable_to_non_nullable
as List<Map<String, Object?>>,
  ));
}

}


/// Adds pattern-matching-related methods to [PullRequestDto].
extension PullRequestDtoPatterns on PullRequestDto {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _PullRequestDto value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _PullRequestDto() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _PullRequestDto value)  $default,){
final _that = this;
switch (_that) {
case _PullRequestDto():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _PullRequestDto value)?  $default,){
final _that = this;
switch (_that) {
case _PullRequestDto() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int number,  String url,  String state,  bool isDraft,  String baseRefName,  String headRefName,  String headRefOid,  String body,  List<Map<String, Object?>> closingIssuesReferences)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _PullRequestDto() when $default != null:
return $default(_that.number,_that.url,_that.state,_that.isDraft,_that.baseRefName,_that.headRefName,_that.headRefOid,_that.body,_that.closingIssuesReferences);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int number,  String url,  String state,  bool isDraft,  String baseRefName,  String headRefName,  String headRefOid,  String body,  List<Map<String, Object?>> closingIssuesReferences)  $default,) {final _that = this;
switch (_that) {
case _PullRequestDto():
return $default(_that.number,_that.url,_that.state,_that.isDraft,_that.baseRefName,_that.headRefName,_that.headRefOid,_that.body,_that.closingIssuesReferences);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int number,  String url,  String state,  bool isDraft,  String baseRefName,  String headRefName,  String headRefOid,  String body,  List<Map<String, Object?>> closingIssuesReferences)?  $default,) {final _that = this;
switch (_that) {
case _PullRequestDto() when $default != null:
return $default(_that.number,_that.url,_that.state,_that.isDraft,_that.baseRefName,_that.headRefName,_that.headRefOid,_that.body,_that.closingIssuesReferences);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _PullRequestDto extends PullRequestDto {
  const _PullRequestDto({required this.number, required this.url, required this.state, this.isDraft = false, this.baseRefName = '', this.headRefName = '', this.headRefOid = '', this.body = '',  List<Map<String, Object?>> closingIssuesReferences = const <Map<String, Object?>>[]}): _closingIssuesReferences = closingIssuesReferences,super._();
  factory _PullRequestDto.fromJson(Map<String, dynamic> json) => _$PullRequestDtoFromJson(json);

@override final  int number;
@override final  String url;
@override final  String state;
@override@JsonKey() final  bool isDraft;
@override@JsonKey() final  String baseRefName;
@override@JsonKey() final  String headRefName;
@override@JsonKey() final  String headRefOid;
@override@JsonKey() final  String body;
 final  List<Map<String, Object?>> _closingIssuesReferences;
@override@JsonKey() List<Map<String, Object?>> get closingIssuesReferences {
  if (_closingIssuesReferences is EqualUnmodifiableListView) return _closingIssuesReferences;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_closingIssuesReferences);
}


/// Create a copy of PullRequestDto
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PullRequestDtoCopyWith<_PullRequestDto> get copyWith => __$PullRequestDtoCopyWithImpl<_PullRequestDto>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$PullRequestDtoToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _PullRequestDto&&(identical(other.number, number) || other.number == number)&&(identical(other.url, url) || other.url == url)&&(identical(other.state, state) || other.state == state)&&(identical(other.isDraft, isDraft) || other.isDraft == isDraft)&&(identical(other.baseRefName, baseRefName) || other.baseRefName == baseRefName)&&(identical(other.headRefName, headRefName) || other.headRefName == headRefName)&&(identical(other.headRefOid, headRefOid) || other.headRefOid == headRefOid)&&(identical(other.body, body) || other.body == body)&&const DeepCollectionEquality().equals(other.closingIssuesReferences, _closingIssuesReferences));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,number,url,state,isDraft,baseRefName,headRefName,headRefOid,body,const DeepCollectionEquality().hash(_closingIssuesReferences));
}

@override
String toString() {
    return 'PullRequestDto(number: $number, url: $url, state: $state, isDraft: $isDraft, baseRefName: $baseRefName, headRefName: $headRefName, headRefOid: $headRefOid, body: $body, closingIssuesReferences: $closingIssuesReferences)';
}


}

/// @nodoc
abstract mixin class _$PullRequestDtoCopyWith<$Res> implements $PullRequestDtoCopyWith<$Res> {
  factory _$PullRequestDtoCopyWith(_PullRequestDto value, $Res Function(_PullRequestDto) _then) = __$PullRequestDtoCopyWithImpl;
@override @useResult
$Res call({
 int number, String url, String state, bool isDraft, String baseRefName, String headRefName, String headRefOid, String body, List<Map<String, Object?>> closingIssuesReferences
});




}
/// @nodoc
class __$PullRequestDtoCopyWithImpl<$Res>
    implements _$PullRequestDtoCopyWith<$Res> {
  __$PullRequestDtoCopyWithImpl(this._self, this._then);

  final _PullRequestDto _self;
  final $Res Function(_PullRequestDto) _then;

/// Create a copy of PullRequestDto
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? number = null,Object? url = null,Object? state = null,Object? isDraft = null,Object? baseRefName = null,Object? headRefName = null,Object? headRefOid = null,Object? body = null,Object? closingIssuesReferences = null,}) {
  return _then(_PullRequestDto(
number: null == number ? _self.number : number // ignore: cast_nullable_to_non_nullable
as int,url: null == url ? _self.url : url // ignore: cast_nullable_to_non_nullable
as String,state: null == state ? _self.state : state // ignore: cast_nullable_to_non_nullable
as String,isDraft: null == isDraft ? _self.isDraft : isDraft // ignore: cast_nullable_to_non_nullable
as bool,baseRefName: null == baseRefName ? _self.baseRefName : baseRefName // ignore: cast_nullable_to_non_nullable
as String,headRefName: null == headRefName ? _self.headRefName : headRefName // ignore: cast_nullable_to_non_nullable
as String,headRefOid: null == headRefOid ? _self.headRefOid : headRefOid // ignore: cast_nullable_to_non_nullable
as String,body: null == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String,closingIssuesReferences: null == closingIssuesReferences ? _self._closingIssuesReferences : closingIssuesReferences // ignore: cast_nullable_to_non_nullable
as List<Map<String, Object?>>,
  ));
}


}

// dart format on
