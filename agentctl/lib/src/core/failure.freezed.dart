// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'failure.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$Failure {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is Failure);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'Failure()';
}


}

/// @nodoc
class $FailureCopyWith<$Res>  {
$FailureCopyWith(Failure _, $Res Function(Failure) __);
}


/// Adds pattern-matching-related methods to [Failure].
extension FailurePatterns on Failure {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( ProcessFailure value)?  process,TResult Function( FileSystemFailure value)?  fileSystem,TResult Function( ParseFailure value)?  parse,TResult Function( TimeoutFailure value)?  timeout,TResult Function( GateFailure value)?  gate,TResult Function( RetriesExhausted value)?  infra,required TResult orElse(),}){
final _that = this;
switch (_that) {
case ProcessFailure() when process != null:
return process(_that);case FileSystemFailure() when fileSystem != null:
return fileSystem(_that);case ParseFailure() when parse != null:
return parse(_that);case TimeoutFailure() when timeout != null:
return timeout(_that);case GateFailure() when gate != null:
return gate(_that);case RetriesExhausted() when infra != null:
return infra(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( ProcessFailure value)  process,required TResult Function( FileSystemFailure value)  fileSystem,required TResult Function( ParseFailure value)  parse,required TResult Function( TimeoutFailure value)  timeout,required TResult Function( GateFailure value)  gate,required TResult Function( RetriesExhausted value)  infra,}){
final _that = this;
switch (_that) {
case ProcessFailure():
return process(_that);case FileSystemFailure():
return fileSystem(_that);case ParseFailure():
return parse(_that);case TimeoutFailure():
return timeout(_that);case GateFailure():
return gate(_that);case RetriesExhausted():
return infra(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( ProcessFailure value)?  process,TResult? Function( FileSystemFailure value)?  fileSystem,TResult? Function( ParseFailure value)?  parse,TResult? Function( TimeoutFailure value)?  timeout,TResult? Function( GateFailure value)?  gate,TResult? Function( RetriesExhausted value)?  infra,}){
final _that = this;
switch (_that) {
case ProcessFailure() when process != null:
return process(_that);case FileSystemFailure() when fileSystem != null:
return fileSystem(_that);case ParseFailure() when parse != null:
return parse(_that);case TimeoutFailure() when timeout != null:
return timeout(_that);case GateFailure() when gate != null:
return gate(_that);case RetriesExhausted() when infra != null:
return infra(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( String command,  int exitCode,  String stderr)?  process,TResult Function( String path,  String reason)?  fileSystem,TResult Function( String source,  String reason)?  parse,TResult Function( String command,  Duration after)?  timeout,TResult Function( String text,  bool isTransient)?  gate,TResult Function( String what,  String lastError)?  infra,required TResult orElse(),}) {final _that = this;
switch (_that) {
case ProcessFailure() when process != null:
return process(_that.command,_that.exitCode,_that.stderr);case FileSystemFailure() when fileSystem != null:
return fileSystem(_that.path,_that.reason);case ParseFailure() when parse != null:
return parse(_that.source,_that.reason);case TimeoutFailure() when timeout != null:
return timeout(_that.command,_that.after);case GateFailure() when gate != null:
return gate(_that.text,_that.isTransient);case RetriesExhausted() when infra != null:
return infra(_that.what,_that.lastError);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( String command,  int exitCode,  String stderr)  process,required TResult Function( String path,  String reason)  fileSystem,required TResult Function( String source,  String reason)  parse,required TResult Function( String command,  Duration after)  timeout,required TResult Function( String text,  bool isTransient)  gate,required TResult Function( String what,  String lastError)  infra,}) {final _that = this;
switch (_that) {
case ProcessFailure():
return process(_that.command,_that.exitCode,_that.stderr);case FileSystemFailure():
return fileSystem(_that.path,_that.reason);case ParseFailure():
return parse(_that.source,_that.reason);case TimeoutFailure():
return timeout(_that.command,_that.after);case GateFailure():
return gate(_that.text,_that.isTransient);case RetriesExhausted():
return infra(_that.what,_that.lastError);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( String command,  int exitCode,  String stderr)?  process,TResult? Function( String path,  String reason)?  fileSystem,TResult? Function( String source,  String reason)?  parse,TResult? Function( String command,  Duration after)?  timeout,TResult? Function( String text,  bool isTransient)?  gate,TResult? Function( String what,  String lastError)?  infra,}) {final _that = this;
switch (_that) {
case ProcessFailure() when process != null:
return process(_that.command,_that.exitCode,_that.stderr);case FileSystemFailure() when fileSystem != null:
return fileSystem(_that.path,_that.reason);case ParseFailure() when parse != null:
return parse(_that.source,_that.reason);case TimeoutFailure() when timeout != null:
return timeout(_that.command,_that.after);case GateFailure() when gate != null:
return gate(_that.text,_that.isTransient);case RetriesExhausted() when infra != null:
return infra(_that.what,_that.lastError);case _:
  return null;

}
}

}

/// @nodoc


class ProcessFailure extends Failure {
  const ProcessFailure(this.command, this.exitCode, this.stderr): super._();
  

 final  String command;
 final  int exitCode;
 final  String stderr;

/// Create a copy of Failure
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ProcessFailureCopyWith<ProcessFailure> get copyWith => _$ProcessFailureCopyWithImpl<ProcessFailure>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ProcessFailure&&(identical(other.command, command) || other.command == command)&&(identical(other.exitCode, exitCode) || other.exitCode == exitCode)&&(identical(other.stderr, stderr) || other.stderr == stderr));
}


@override
int get hashCode {
    return Object.hash(runtimeType,command,exitCode,stderr);
}

@override
String toString() {
    return 'Failure.process(command: $command, exitCode: $exitCode, stderr: $stderr)';
}


}

/// @nodoc
abstract mixin class $ProcessFailureCopyWith<$Res> implements $FailureCopyWith<$Res> {
  factory $ProcessFailureCopyWith(ProcessFailure value, $Res Function(ProcessFailure) _then) = _$ProcessFailureCopyWithImpl;
@useResult
$Res call({
 String command, int exitCode, String stderr
});




}
/// @nodoc
class _$ProcessFailureCopyWithImpl<$Res>
    implements $ProcessFailureCopyWith<$Res> {
  _$ProcessFailureCopyWithImpl(this._self, this._then);

  final ProcessFailure _self;
  final $Res Function(ProcessFailure) _then;

/// Create a copy of Failure
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? command = null,Object? exitCode = null,Object? stderr = null,}) {
  return _then(ProcessFailure(
null == command ? _self.command : command // ignore: cast_nullable_to_non_nullable
as String,null == exitCode ? _self.exitCode : exitCode // ignore: cast_nullable_to_non_nullable
as int,null == stderr ? _self.stderr : stderr // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class FileSystemFailure extends Failure {
  const FileSystemFailure(this.path, this.reason): super._();
  

 final  String path;
 final  String reason;

/// Create a copy of Failure
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FileSystemFailureCopyWith<FileSystemFailure> get copyWith => _$FileSystemFailureCopyWithImpl<FileSystemFailure>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is FileSystemFailure&&(identical(other.path, path) || other.path == path)&&(identical(other.reason, reason) || other.reason == reason));
}


@override
int get hashCode {
    return Object.hash(runtimeType,path,reason);
}

@override
String toString() {
    return 'Failure.fileSystem(path: $path, reason: $reason)';
}


}

/// @nodoc
abstract mixin class $FileSystemFailureCopyWith<$Res> implements $FailureCopyWith<$Res> {
  factory $FileSystemFailureCopyWith(FileSystemFailure value, $Res Function(FileSystemFailure) _then) = _$FileSystemFailureCopyWithImpl;
@useResult
$Res call({
 String path, String reason
});




}
/// @nodoc
class _$FileSystemFailureCopyWithImpl<$Res>
    implements $FileSystemFailureCopyWith<$Res> {
  _$FileSystemFailureCopyWithImpl(this._self, this._then);

  final FileSystemFailure _self;
  final $Res Function(FileSystemFailure) _then;

/// Create a copy of Failure
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? path = null,Object? reason = null,}) {
  return _then(FileSystemFailure(
null == path ? _self.path : path // ignore: cast_nullable_to_non_nullable
as String,null == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class ParseFailure extends Failure {
  const ParseFailure(this.source, this.reason): super._();
  

 final  String source;
 final  String reason;

/// Create a copy of Failure
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ParseFailureCopyWith<ParseFailure> get copyWith => _$ParseFailureCopyWithImpl<ParseFailure>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ParseFailure&&(identical(other.source, source) || other.source == source)&&(identical(other.reason, reason) || other.reason == reason));
}


@override
int get hashCode {
    return Object.hash(runtimeType,source,reason);
}

@override
String toString() {
    return 'Failure.parse(source: $source, reason: $reason)';
}


}

/// @nodoc
abstract mixin class $ParseFailureCopyWith<$Res> implements $FailureCopyWith<$Res> {
  factory $ParseFailureCopyWith(ParseFailure value, $Res Function(ParseFailure) _then) = _$ParseFailureCopyWithImpl;
@useResult
$Res call({
 String source, String reason
});




}
/// @nodoc
class _$ParseFailureCopyWithImpl<$Res>
    implements $ParseFailureCopyWith<$Res> {
  _$ParseFailureCopyWithImpl(this._self, this._then);

  final ParseFailure _self;
  final $Res Function(ParseFailure) _then;

/// Create a copy of Failure
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? source = null,Object? reason = null,}) {
  return _then(ParseFailure(
null == source ? _self.source : source // ignore: cast_nullable_to_non_nullable
as String,null == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class TimeoutFailure extends Failure {
  const TimeoutFailure(this.command, this.after): super._();
  

 final  String command;
 final  Duration after;

/// Create a copy of Failure
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$TimeoutFailureCopyWith<TimeoutFailure> get copyWith => _$TimeoutFailureCopyWithImpl<TimeoutFailure>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is TimeoutFailure&&(identical(other.command, command) || other.command == command)&&(identical(other.after, after) || other.after == after));
}


@override
int get hashCode {
    return Object.hash(runtimeType,command,after);
}

@override
String toString() {
    return 'Failure.timeout(command: $command, after: $after)';
}


}

/// @nodoc
abstract mixin class $TimeoutFailureCopyWith<$Res> implements $FailureCopyWith<$Res> {
  factory $TimeoutFailureCopyWith(TimeoutFailure value, $Res Function(TimeoutFailure) _then) = _$TimeoutFailureCopyWithImpl;
@useResult
$Res call({
 String command, Duration after
});




}
/// @nodoc
class _$TimeoutFailureCopyWithImpl<$Res>
    implements $TimeoutFailureCopyWith<$Res> {
  _$TimeoutFailureCopyWithImpl(this._self, this._then);

  final TimeoutFailure _self;
  final $Res Function(TimeoutFailure) _then;

/// Create a copy of Failure
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? command = null,Object? after = null,}) {
  return _then(TimeoutFailure(
null == command ? _self.command : command // ignore: cast_nullable_to_non_nullable
as String,null == after ? _self.after : after // ignore: cast_nullable_to_non_nullable
as Duration,
  ));
}


}

/// @nodoc


class GateFailure extends Failure {
  const GateFailure(this.text, {this.isTransient = false}): super._();
  

 final  String text;
@JsonKey() final  bool isTransient;

/// Create a copy of Failure
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$GateFailureCopyWith<GateFailure> get copyWith => _$GateFailureCopyWithImpl<GateFailure>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is GateFailure&&(identical(other.text, text) || other.text == text)&&(identical(other.isTransient, isTransient) || other.isTransient == isTransient));
}


@override
int get hashCode {
    return Object.hash(runtimeType,text,isTransient);
}

@override
String toString() {
    return 'Failure.gate(text: $text, isTransient: $isTransient)';
}


}

/// @nodoc
abstract mixin class $GateFailureCopyWith<$Res> implements $FailureCopyWith<$Res> {
  factory $GateFailureCopyWith(GateFailure value, $Res Function(GateFailure) _then) = _$GateFailureCopyWithImpl;
@useResult
$Res call({
 String text, bool isTransient
});




}
/// @nodoc
class _$GateFailureCopyWithImpl<$Res>
    implements $GateFailureCopyWith<$Res> {
  _$GateFailureCopyWithImpl(this._self, this._then);

  final GateFailure _self;
  final $Res Function(GateFailure) _then;

/// Create a copy of Failure
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? text = null,Object? isTransient = null,}) {
  return _then(GateFailure(
null == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String,isTransient: null == isTransient ? _self.isTransient : isTransient // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc


class RetriesExhausted extends Failure {
  const RetriesExhausted(this.what, this.lastError): super._();
  

 final  String what;
 final  String lastError;

/// Create a copy of Failure
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RetriesExhaustedCopyWith<RetriesExhausted> get copyWith => _$RetriesExhaustedCopyWithImpl<RetriesExhausted>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is RetriesExhausted&&(identical(other.what, what) || other.what == what)&&(identical(other.lastError, lastError) || other.lastError == lastError));
}


@override
int get hashCode {
    return Object.hash(runtimeType,what,lastError);
}

@override
String toString() {
    return 'Failure.infra(what: $what, lastError: $lastError)';
}


}

/// @nodoc
abstract mixin class $RetriesExhaustedCopyWith<$Res> implements $FailureCopyWith<$Res> {
  factory $RetriesExhaustedCopyWith(RetriesExhausted value, $Res Function(RetriesExhausted) _then) = _$RetriesExhaustedCopyWithImpl;
@useResult
$Res call({
 String what, String lastError
});




}
/// @nodoc
class _$RetriesExhaustedCopyWithImpl<$Res>
    implements $RetriesExhaustedCopyWith<$Res> {
  _$RetriesExhaustedCopyWithImpl(this._self, this._then);

  final RetriesExhausted _self;
  final $Res Function(RetriesExhausted) _then;

/// Create a copy of Failure
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? what = null,Object? lastError = null,}) {
  return _then(RetriesExhausted(
null == what ? _self.what : what // ignore: cast_nullable_to_non_nullable
as String,null == lastError ? _self.lastError : lastError // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

// dart format on
