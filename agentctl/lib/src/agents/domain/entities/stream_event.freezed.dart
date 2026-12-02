// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'stream_event.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$StreamEvent {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is StreamEvent);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'StreamEvent()';
}


}

/// @nodoc
class $StreamEventCopyWith<$Res>  {
$StreamEventCopyWith(StreamEvent _, $Res Function(StreamEvent) __);
}


/// Adds pattern-matching-related methods to [StreamEvent].
extension StreamEventPatterns on StreamEvent {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( InitEvent value)?  init,TResult Function( AssistantEvent value)?  assistant,TResult Function( RateLimitEvent value)?  rateLimit,TResult Function( CompactBoundaryEvent value)?  compactBoundary,TResult Function( ResultEvent value)?  result,TResult Function( OtherEvent value)?  other,required TResult orElse(),}){
final _that = this;
switch (_that) {
case InitEvent() when init != null:
return init(_that);case AssistantEvent() when assistant != null:
return assistant(_that);case RateLimitEvent() when rateLimit != null:
return rateLimit(_that);case CompactBoundaryEvent() when compactBoundary != null:
return compactBoundary(_that);case ResultEvent() when result != null:
return result(_that);case OtherEvent() when other != null:
return other(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( InitEvent value)  init,required TResult Function( AssistantEvent value)  assistant,required TResult Function( RateLimitEvent value)  rateLimit,required TResult Function( CompactBoundaryEvent value)  compactBoundary,required TResult Function( ResultEvent value)  result,required TResult Function( OtherEvent value)  other,}){
final _that = this;
switch (_that) {
case InitEvent():
return init(_that);case AssistantEvent():
return assistant(_that);case RateLimitEvent():
return rateLimit(_that);case CompactBoundaryEvent():
return compactBoundary(_that);case ResultEvent():
return result(_that);case OtherEvent():
return other(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( InitEvent value)?  init,TResult? Function( AssistantEvent value)?  assistant,TResult? Function( RateLimitEvent value)?  rateLimit,TResult? Function( CompactBoundaryEvent value)?  compactBoundary,TResult? Function( ResultEvent value)?  result,TResult? Function( OtherEvent value)?  other,}){
final _that = this;
switch (_that) {
case InitEvent() when init != null:
return init(_that);case AssistantEvent() when assistant != null:
return assistant(_that);case RateLimitEvent() when rateLimit != null:
return rateLimit(_that);case CompactBoundaryEvent() when compactBoundary != null:
return compactBoundary(_that);case ResultEvent() when result != null:
return result(_that);case OtherEvent() when other != null:
return other(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( List<String> tools,  List<String> agents,  List<String> skills,  List<String> slashCommands)?  init,TResult Function( String messageId,  Usage usage,  List<({Map<String, Object?> input, String name,})> toolUses,  String model,  int cacheWrite1h)?  assistant,TResult Function( String status,  DateTime? resetsAt)?  rateLimit,TResult Function( String? trigger,  int? preTokens)?  compactBoundary,TResult Function( Map<String, Object?> raw)?  result,TResult Function( String type)?  other,required TResult orElse(),}) {final _that = this;
switch (_that) {
case InitEvent() when init != null:
return init(_that.tools,_that.agents,_that.skills,_that.slashCommands);case AssistantEvent() when assistant != null:
return assistant(_that.messageId,_that.usage,_that.toolUses,_that.model,_that.cacheWrite1h);case RateLimitEvent() when rateLimit != null:
return rateLimit(_that.status,_that.resetsAt);case CompactBoundaryEvent() when compactBoundary != null:
return compactBoundary(_that.trigger,_that.preTokens);case ResultEvent() when result != null:
return result(_that.raw);case OtherEvent() when other != null:
return other(_that.type);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( List<String> tools,  List<String> agents,  List<String> skills,  List<String> slashCommands)  init,required TResult Function( String messageId,  Usage usage,  List<({Map<String, Object?> input, String name,})> toolUses,  String model,  int cacheWrite1h)  assistant,required TResult Function( String status,  DateTime? resetsAt)  rateLimit,required TResult Function( String? trigger,  int? preTokens)  compactBoundary,required TResult Function( Map<String, Object?> raw)  result,required TResult Function( String type)  other,}) {final _that = this;
switch (_that) {
case InitEvent():
return init(_that.tools,_that.agents,_that.skills,_that.slashCommands);case AssistantEvent():
return assistant(_that.messageId,_that.usage,_that.toolUses,_that.model,_that.cacheWrite1h);case RateLimitEvent():
return rateLimit(_that.status,_that.resetsAt);case CompactBoundaryEvent():
return compactBoundary(_that.trigger,_that.preTokens);case ResultEvent():
return result(_that.raw);case OtherEvent():
return other(_that.type);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( List<String> tools,  List<String> agents,  List<String> skills,  List<String> slashCommands)?  init,TResult? Function( String messageId,  Usage usage,  List<({Map<String, Object?> input, String name,})> toolUses,  String model,  int cacheWrite1h)?  assistant,TResult? Function( String status,  DateTime? resetsAt)?  rateLimit,TResult? Function( String? trigger,  int? preTokens)?  compactBoundary,TResult? Function( Map<String, Object?> raw)?  result,TResult? Function( String type)?  other,}) {final _that = this;
switch (_that) {
case InitEvent() when init != null:
return init(_that.tools,_that.agents,_that.skills,_that.slashCommands);case AssistantEvent() when assistant != null:
return assistant(_that.messageId,_that.usage,_that.toolUses,_that.model,_that.cacheWrite1h);case RateLimitEvent() when rateLimit != null:
return rateLimit(_that.status,_that.resetsAt);case CompactBoundaryEvent() when compactBoundary != null:
return compactBoundary(_that.trigger,_that.preTokens);case ResultEvent() when result != null:
return result(_that.raw);case OtherEvent() when other != null:
return other(_that.type);case _:
  return null;

}
}

}

/// @nodoc


class InitEvent implements StreamEvent {
  const InitEvent({required  List<String> tools, required  List<String> agents, required  List<String> skills, required  List<String> slashCommands}): _tools = tools,_agents = agents,_skills = skills,_slashCommands = slashCommands;
  

 final  List<String> _tools;
 List<String> get tools {
  if (_tools is EqualUnmodifiableListView) return _tools;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_tools);
}

 final  List<String> _agents;
 List<String> get agents {
  if (_agents is EqualUnmodifiableListView) return _agents;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_agents);
}

 final  List<String> _skills;
 List<String> get skills {
  if (_skills is EqualUnmodifiableListView) return _skills;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_skills);
}

 final  List<String> _slashCommands;
 List<String> get slashCommands {
  if (_slashCommands is EqualUnmodifiableListView) return _slashCommands;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_slashCommands);
}


/// Create a copy of StreamEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$InitEventCopyWith<InitEvent> get copyWith => _$InitEventCopyWithImpl<InitEvent>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is InitEvent&&const DeepCollectionEquality().equals(other.tools, _tools)&&const DeepCollectionEquality().equals(other.agents, _agents)&&const DeepCollectionEquality().equals(other.skills, _skills)&&const DeepCollectionEquality().equals(other.slashCommands, _slashCommands));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_tools),const DeepCollectionEquality().hash(_agents),const DeepCollectionEquality().hash(_skills),const DeepCollectionEquality().hash(_slashCommands));
}

@override
String toString() {
    return 'StreamEvent.init(tools: $tools, agents: $agents, skills: $skills, slashCommands: $slashCommands)';
}


}

/// @nodoc
abstract mixin class $InitEventCopyWith<$Res> implements $StreamEventCopyWith<$Res> {
  factory $InitEventCopyWith(InitEvent value, $Res Function(InitEvent) _then) = _$InitEventCopyWithImpl;
@useResult
$Res call({
 List<String> tools, List<String> agents, List<String> skills, List<String> slashCommands
});




}
/// @nodoc
class _$InitEventCopyWithImpl<$Res>
    implements $InitEventCopyWith<$Res> {
  _$InitEventCopyWithImpl(this._self, this._then);

  final InitEvent _self;
  final $Res Function(InitEvent) _then;

/// Create a copy of StreamEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? tools = null,Object? agents = null,Object? skills = null,Object? slashCommands = null,}) {
  return _then(InitEvent(
tools: null == tools ? _self._tools : tools // ignore: cast_nullable_to_non_nullable
as List<String>,agents: null == agents ? _self._agents : agents // ignore: cast_nullable_to_non_nullable
as List<String>,skills: null == skills ? _self._skills : skills // ignore: cast_nullable_to_non_nullable
as List<String>,slashCommands: null == slashCommands ? _self._slashCommands : slashCommands // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}


}

/// @nodoc


class AssistantEvent implements StreamEvent {
  const AssistantEvent({required this.messageId, required this.usage, required  List<({Map<String, Object?> input, String name,})> toolUses, this.model = '', this.cacheWrite1h = 0}): _toolUses = toolUses;
  

 final  String messageId;
 final  Usage usage;
 final  List<({Map<String, Object?> input, String name,})> _toolUses;
 List<({Map<String, Object?> input, String name,})> get toolUses {
  if (_toolUses is EqualUnmodifiableListView) return _toolUses;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_toolUses);
}

@JsonKey() final  String model;
/// The part of `usage.cacheWrite` written to the 1-hour cache.
@JsonKey() final  int cacheWrite1h;

/// Create a copy of StreamEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AssistantEventCopyWith<AssistantEvent> get copyWith => _$AssistantEventCopyWithImpl<AssistantEvent>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is AssistantEvent&&(identical(other.messageId, messageId) || other.messageId == messageId)&&(identical(other.usage, usage) || other.usage == usage)&&const DeepCollectionEquality().equals(other.toolUses, _toolUses)&&(identical(other.model, model) || other.model == model)&&(identical(other.cacheWrite1h, cacheWrite1h) || other.cacheWrite1h == cacheWrite1h));
}


@override
int get hashCode {
    return Object.hash(runtimeType,messageId,usage,const DeepCollectionEquality().hash(_toolUses),model,cacheWrite1h);
}

@override
String toString() {
    return 'StreamEvent.assistant(messageId: $messageId, usage: $usage, toolUses: $toolUses, model: $model, cacheWrite1h: $cacheWrite1h)';
}


}

/// @nodoc
abstract mixin class $AssistantEventCopyWith<$Res> implements $StreamEventCopyWith<$Res> {
  factory $AssistantEventCopyWith(AssistantEvent value, $Res Function(AssistantEvent) _then) = _$AssistantEventCopyWithImpl;
@useResult
$Res call({
 String messageId, Usage usage, List<({Map<String, Object?> input, String name,})> toolUses, String model, int cacheWrite1h
});




}
/// @nodoc
class _$AssistantEventCopyWithImpl<$Res>
    implements $AssistantEventCopyWith<$Res> {
  _$AssistantEventCopyWithImpl(this._self, this._then);

  final AssistantEvent _self;
  final $Res Function(AssistantEvent) _then;

/// Create a copy of StreamEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? messageId = null,Object? usage = null,Object? toolUses = null,Object? model = null,Object? cacheWrite1h = null,}) {
  return _then(AssistantEvent(
messageId: null == messageId ? _self.messageId : messageId // ignore: cast_nullable_to_non_nullable
as String,usage: null == usage ? _self.usage : usage // ignore: cast_nullable_to_non_nullable
as Usage,toolUses: null == toolUses ? _self._toolUses : toolUses // ignore: cast_nullable_to_non_nullable
as List<({Map<String, Object?> input, String name,})>,model: null == model ? _self.model : model // ignore: cast_nullable_to_non_nullable
as String,cacheWrite1h: null == cacheWrite1h ? _self.cacheWrite1h : cacheWrite1h // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

/// @nodoc


class RateLimitEvent implements StreamEvent {
  const RateLimitEvent({required this.status, this.resetsAt});
  

 final  String status;
 final  DateTime? resetsAt;

/// Create a copy of StreamEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RateLimitEventCopyWith<RateLimitEvent> get copyWith => _$RateLimitEventCopyWithImpl<RateLimitEvent>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is RateLimitEvent&&(identical(other.status, status) || other.status == status)&&(identical(other.resetsAt, resetsAt) || other.resetsAt == resetsAt));
}


@override
int get hashCode {
    return Object.hash(runtimeType,status,resetsAt);
}

@override
String toString() {
    return 'StreamEvent.rateLimit(status: $status, resetsAt: $resetsAt)';
}


}

/// @nodoc
abstract mixin class $RateLimitEventCopyWith<$Res> implements $StreamEventCopyWith<$Res> {
  factory $RateLimitEventCopyWith(RateLimitEvent value, $Res Function(RateLimitEvent) _then) = _$RateLimitEventCopyWithImpl;
@useResult
$Res call({
 String status, DateTime? resetsAt
});




}
/// @nodoc
class _$RateLimitEventCopyWithImpl<$Res>
    implements $RateLimitEventCopyWith<$Res> {
  _$RateLimitEventCopyWithImpl(this._self, this._then);

  final RateLimitEvent _self;
  final $Res Function(RateLimitEvent) _then;

/// Create a copy of StreamEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? status = null,Object? resetsAt = freezed,}) {
  return _then(RateLimitEvent(
status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,resetsAt: freezed == resetsAt ? _self.resetsAt : resetsAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

/// @nodoc


class CompactBoundaryEvent implements StreamEvent {
  const CompactBoundaryEvent({this.trigger, this.preTokens});
  

 final  String? trigger;
 final  int? preTokens;

/// Create a copy of StreamEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CompactBoundaryEventCopyWith<CompactBoundaryEvent> get copyWith => _$CompactBoundaryEventCopyWithImpl<CompactBoundaryEvent>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is CompactBoundaryEvent&&(identical(other.trigger, trigger) || other.trigger == trigger)&&(identical(other.preTokens, preTokens) || other.preTokens == preTokens));
}


@override
int get hashCode {
    return Object.hash(runtimeType,trigger,preTokens);
}

@override
String toString() {
    return 'StreamEvent.compactBoundary(trigger: $trigger, preTokens: $preTokens)';
}


}

/// @nodoc
abstract mixin class $CompactBoundaryEventCopyWith<$Res> implements $StreamEventCopyWith<$Res> {
  factory $CompactBoundaryEventCopyWith(CompactBoundaryEvent value, $Res Function(CompactBoundaryEvent) _then) = _$CompactBoundaryEventCopyWithImpl;
@useResult
$Res call({
 String? trigger, int? preTokens
});




}
/// @nodoc
class _$CompactBoundaryEventCopyWithImpl<$Res>
    implements $CompactBoundaryEventCopyWith<$Res> {
  _$CompactBoundaryEventCopyWithImpl(this._self, this._then);

  final CompactBoundaryEvent _self;
  final $Res Function(CompactBoundaryEvent) _then;

/// Create a copy of StreamEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? trigger = freezed,Object? preTokens = freezed,}) {
  return _then(CompactBoundaryEvent(
trigger: freezed == trigger ? _self.trigger : trigger // ignore: cast_nullable_to_non_nullable
as String?,preTokens: freezed == preTokens ? _self.preTokens : preTokens // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}


}

/// @nodoc


class ResultEvent implements StreamEvent {
  const ResultEvent( Map<String, Object?> raw): _raw = raw;
  

 final  Map<String, Object?> _raw;
 Map<String, Object?> get raw {
  if (_raw is EqualUnmodifiableMapView) return _raw;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_raw);
}


/// Create a copy of StreamEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ResultEventCopyWith<ResultEvent> get copyWith => _$ResultEventCopyWithImpl<ResultEvent>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ResultEvent&&const DeepCollectionEquality().equals(other.raw, _raw));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_raw));
}

@override
String toString() {
    return 'StreamEvent.result(raw: $raw)';
}


}

/// @nodoc
abstract mixin class $ResultEventCopyWith<$Res> implements $StreamEventCopyWith<$Res> {
  factory $ResultEventCopyWith(ResultEvent value, $Res Function(ResultEvent) _then) = _$ResultEventCopyWithImpl;
@useResult
$Res call({
 Map<String, Object?> raw
});




}
/// @nodoc
class _$ResultEventCopyWithImpl<$Res>
    implements $ResultEventCopyWith<$Res> {
  _$ResultEventCopyWithImpl(this._self, this._then);

  final ResultEvent _self;
  final $Res Function(ResultEvent) _then;

/// Create a copy of StreamEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? raw = null,}) {
  return _then(ResultEvent(
null == raw ? _self._raw : raw // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>,
  ));
}


}

/// @nodoc


class OtherEvent implements StreamEvent {
  const OtherEvent(this.type);
  

 final  String type;

/// Create a copy of StreamEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$OtherEventCopyWith<OtherEvent> get copyWith => _$OtherEventCopyWithImpl<OtherEvent>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is OtherEvent&&(identical(other.type, type) || other.type == type));
}


@override
int get hashCode {
    return Object.hash(runtimeType,type);
}

@override
String toString() {
    return 'StreamEvent.other(type: $type)';
}


}

/// @nodoc
abstract mixin class $OtherEventCopyWith<$Res> implements $StreamEventCopyWith<$Res> {
  factory $OtherEventCopyWith(OtherEvent value, $Res Function(OtherEvent) _then) = _$OtherEventCopyWithImpl;
@useResult
$Res call({
 String type
});




}
/// @nodoc
class _$OtherEventCopyWithImpl<$Res>
    implements $OtherEventCopyWith<$Res> {
  _$OtherEventCopyWithImpl(this._self, this._then);

  final OtherEvent _self;
  final $Res Function(OtherEvent) _then;

/// Create a copy of StreamEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? type = null,}) {
  return _then(OtherEvent(
null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

// dart format on
