// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'github_entities.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$PullRequest {

 int get number; String get url;/// `OPEN`, `CLOSED` or `MERGED`.
 String get state; bool get isDraft;/// `baseRefName`: the branch the PR targets.
 String get base;/// `headRefName`: the PR's branch; empty when the query did not ask.
 String get head;/// `headRefOid`: the commit the PR's branch points at.
 String get headOid; String get body;/// The issues in the PR's Development panel (`closingIssuesReferences`).
 List<int> get linkedIssues;
/// Create a copy of PullRequest
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PullRequestCopyWith<PullRequest> get copyWith => _$PullRequestCopyWithImpl<PullRequest>(this as PullRequest, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as PullRequest;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PullRequest&&(identical(other.number, _this.number) || other.number == _this.number)&&(identical(other.url, _this.url) || other.url == _this.url)&&(identical(other.state, _this.state) || other.state == _this.state)&&(identical(other.isDraft, _this.isDraft) || other.isDraft == _this.isDraft)&&(identical(other.base, _this.base) || other.base == _this.base)&&(identical(other.head, _this.head) || other.head == _this.head)&&(identical(other.headOid, _this.headOid) || other.headOid == _this.headOid)&&(identical(other.body, _this.body) || other.body == _this.body)&&const DeepCollectionEquality().equals(other.linkedIssues, _this.linkedIssues));
}


@override
int get hashCode {
  final _this = this as PullRequest;
  return Object.hash(runtimeType,_this.number,_this.url,_this.state,_this.isDraft,_this.base,_this.head,_this.headOid,_this.body,const DeepCollectionEquality().hash(_this.linkedIssues));
}

@override
String toString() {
  final _this = this as PullRequest;
  return 'PullRequest(number: ${_this.number}, url: ${_this.url}, state: ${_this.state}, isDraft: ${_this.isDraft}, base: ${_this.base}, head: ${_this.head}, headOid: ${_this.headOid}, body: ${_this.body}, linkedIssues: ${_this.linkedIssues})';
}


}

/// @nodoc
abstract mixin class $PullRequestCopyWith<$Res>  {
  factory $PullRequestCopyWith(PullRequest value, $Res Function(PullRequest) _then) = _$PullRequestCopyWithImpl;
@useResult
$Res call({
 int number, String url, String state, bool isDraft, String base, String head, String headOid, String body, List<int> linkedIssues
});




}
/// @nodoc
class _$PullRequestCopyWithImpl<$Res>
    implements $PullRequestCopyWith<$Res> {
  _$PullRequestCopyWithImpl(this._self, this._then);

  final PullRequest _self;
  final $Res Function(PullRequest) _then;

/// Create a copy of PullRequest
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? number = null,Object? url = null,Object? state = null,Object? isDraft = null,Object? base = null,Object? head = null,Object? headOid = null,Object? body = null,Object? linkedIssues = null,}) {
  return _then(PullRequest(
null == number ? _self.number : number // ignore: cast_nullable_to_non_nullable
as int,null == url ? _self.url : url // ignore: cast_nullable_to_non_nullable
as String,null == state ? _self.state : state // ignore: cast_nullable_to_non_nullable
as String,isDraft: null == isDraft ? _self.isDraft : isDraft // ignore: cast_nullable_to_non_nullable
as bool,base: null == base ? _self.base : base // ignore: cast_nullable_to_non_nullable
as String,head: null == head ? _self.head : head // ignore: cast_nullable_to_non_nullable
as String,headOid: null == headOid ? _self.headOid : headOid // ignore: cast_nullable_to_non_nullable
as String,body: null == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String,linkedIssues: null == linkedIssues ? _self.linkedIssues : linkedIssues // ignore: cast_nullable_to_non_nullable
as List<int>,
  ));
}

}


/// Adds pattern-matching-related methods to [PullRequest].
extension PullRequestPatterns on PullRequest {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _PullRequest value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _PullRequest() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _PullRequest value)  $default,){
final _that = this;
switch (_that) {
case _PullRequest():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _PullRequest value)?  $default,){
final _that = this;
switch (_that) {
case _PullRequest() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int number,  String url,  String state,  bool isDraft,  String base,  String head,  String headOid,  String body,  List<int> linkedIssues)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _PullRequest() when $default != null:
return $default(_that.number,_that.url,_that.state,_that.isDraft,_that.base,_that.head,_that.headOid,_that.body,_that.linkedIssues);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int number,  String url,  String state,  bool isDraft,  String base,  String head,  String headOid,  String body,  List<int> linkedIssues)  $default,) {final _that = this;
switch (_that) {
case _PullRequest():
return $default(_that.number,_that.url,_that.state,_that.isDraft,_that.base,_that.head,_that.headOid,_that.body,_that.linkedIssues);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int number,  String url,  String state,  bool isDraft,  String base,  String head,  String headOid,  String body,  List<int> linkedIssues)?  $default,) {final _that = this;
switch (_that) {
case _PullRequest() when $default != null:
return $default(_that.number,_that.url,_that.state,_that.isDraft,_that.base,_that.head,_that.headOid,_that.body,_that.linkedIssues);case _:
  return null;

}
}

}

/// @nodoc


class _PullRequest extends PullRequest {
  const _PullRequest(this.number, this.url, this.state, {this.isDraft = false, this.base = '', this.head = '', this.headOid = '', this.body = '',  List<int> linkedIssues = const <int>[]}): _linkedIssues = linkedIssues,super._();
  

@override final  int number;
@override final  String url;
/// `OPEN`, `CLOSED` or `MERGED`.
@override final  String state;
@override@JsonKey() final  bool isDraft;
/// `baseRefName`: the branch the PR targets.
@override@JsonKey() final  String base;
/// `headRefName`: the PR's branch; empty when the query did not ask.
@override@JsonKey() final  String head;
/// `headRefOid`: the commit the PR's branch points at.
@override@JsonKey() final  String headOid;
@override@JsonKey() final  String body;
/// The issues in the PR's Development panel (`closingIssuesReferences`).
 final  List<int> _linkedIssues;
/// The issues in the PR's Development panel (`closingIssuesReferences`).
@override@JsonKey() List<int> get linkedIssues {
  if (_linkedIssues is EqualUnmodifiableListView) return _linkedIssues;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_linkedIssues);
}


/// Create a copy of PullRequest
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PullRequestCopyWith<_PullRequest> get copyWith => __$PullRequestCopyWithImpl<_PullRequest>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _PullRequest&&(identical(other.number, number) || other.number == number)&&(identical(other.url, url) || other.url == url)&&(identical(other.state, state) || other.state == state)&&(identical(other.isDraft, isDraft) || other.isDraft == isDraft)&&(identical(other.base, base) || other.base == base)&&(identical(other.head, head) || other.head == head)&&(identical(other.headOid, headOid) || other.headOid == headOid)&&(identical(other.body, body) || other.body == body)&&const DeepCollectionEquality().equals(other.linkedIssues, _linkedIssues));
}


@override
int get hashCode {
    return Object.hash(runtimeType,number,url,state,isDraft,base,head,headOid,body,const DeepCollectionEquality().hash(_linkedIssues));
}

@override
String toString() {
    return 'PullRequest(number: $number, url: $url, state: $state, isDraft: $isDraft, base: $base, head: $head, headOid: $headOid, body: $body, linkedIssues: $linkedIssues)';
}


}

/// @nodoc
abstract mixin class _$PullRequestCopyWith<$Res> implements $PullRequestCopyWith<$Res> {
  factory _$PullRequestCopyWith(_PullRequest value, $Res Function(_PullRequest) _then) = __$PullRequestCopyWithImpl;
@override @useResult
$Res call({
 int number, String url, String state, bool isDraft, String base, String head, String headOid, String body, List<int> linkedIssues
});




}
/// @nodoc
class __$PullRequestCopyWithImpl<$Res>
    implements _$PullRequestCopyWith<$Res> {
  __$PullRequestCopyWithImpl(this._self, this._then);

  final _PullRequest _self;
  final $Res Function(_PullRequest) _then;

/// Create a copy of PullRequest
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? number = null,Object? url = null,Object? state = null,Object? isDraft = null,Object? base = null,Object? head = null,Object? headOid = null,Object? body = null,Object? linkedIssues = null,}) {
  return _then(_PullRequest(
null == number ? _self.number : number // ignore: cast_nullable_to_non_nullable
as int,null == url ? _self.url : url // ignore: cast_nullable_to_non_nullable
as String,null == state ? _self.state : state // ignore: cast_nullable_to_non_nullable
as String,isDraft: null == isDraft ? _self.isDraft : isDraft // ignore: cast_nullable_to_non_nullable
as bool,base: null == base ? _self.base : base // ignore: cast_nullable_to_non_nullable
as String,head: null == head ? _self.head : head // ignore: cast_nullable_to_non_nullable
as String,headOid: null == headOid ? _self.headOid : headOid // ignore: cast_nullable_to_non_nullable
as String,body: null == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String,linkedIssues: null == linkedIssues ? _self._linkedIssues : linkedIssues // ignore: cast_nullable_to_non_nullable
as List<int>,
  ));
}


}

/// @nodoc
mixin _$Issue {

 int get number; String get url;/// `OPEN` or `CLOSED`.
 String get state; String get title; String get body;/// The milestone's title, null when the issue has none.
 String? get milestone; int? get milestoneNumber;
/// Create a copy of Issue
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$IssueCopyWith<Issue> get copyWith => _$IssueCopyWithImpl<Issue>(this as Issue, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as Issue;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Issue&&(identical(other.number, _this.number) || other.number == _this.number)&&(identical(other.url, _this.url) || other.url == _this.url)&&(identical(other.state, _this.state) || other.state == _this.state)&&(identical(other.title, _this.title) || other.title == _this.title)&&(identical(other.body, _this.body) || other.body == _this.body)&&(identical(other.milestone, _this.milestone) || other.milestone == _this.milestone)&&(identical(other.milestoneNumber, _this.milestoneNumber) || other.milestoneNumber == _this.milestoneNumber));
}


@override
int get hashCode {
  final _this = this as Issue;
  return Object.hash(runtimeType,_this.number,_this.url,_this.state,_this.title,_this.body,_this.milestone,_this.milestoneNumber);
}

@override
String toString() {
  final _this = this as Issue;
  return 'Issue(number: ${_this.number}, url: ${_this.url}, state: ${_this.state}, title: ${_this.title}, body: ${_this.body}, milestone: ${_this.milestone}, milestoneNumber: ${_this.milestoneNumber})';
}


}

/// @nodoc
abstract mixin class $IssueCopyWith<$Res>  {
  factory $IssueCopyWith(Issue value, $Res Function(Issue) _then) = _$IssueCopyWithImpl;
@useResult
$Res call({
 int number, String url, String state, String title, String body, String? milestone, int? milestoneNumber
});




}
/// @nodoc
class _$IssueCopyWithImpl<$Res>
    implements $IssueCopyWith<$Res> {
  _$IssueCopyWithImpl(this._self, this._then);

  final Issue _self;
  final $Res Function(Issue) _then;

/// Create a copy of Issue
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? number = null,Object? url = null,Object? state = null,Object? title = null,Object? body = null,Object? milestone = freezed,Object? milestoneNumber = freezed,}) {
  return _then(Issue(
null == number ? _self.number : number // ignore: cast_nullable_to_non_nullable
as int,null == url ? _self.url : url // ignore: cast_nullable_to_non_nullable
as String,null == state ? _self.state : state // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,body: null == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String,milestone: freezed == milestone ? _self.milestone : milestone // ignore: cast_nullable_to_non_nullable
as String?,milestoneNumber: freezed == milestoneNumber ? _self.milestoneNumber : milestoneNumber // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}

}


/// Adds pattern-matching-related methods to [Issue].
extension IssuePatterns on Issue {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Issue value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Issue() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Issue value)  $default,){
final _that = this;
switch (_that) {
case _Issue():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Issue value)?  $default,){
final _that = this;
switch (_that) {
case _Issue() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int number,  String url,  String state,  String title,  String body,  String? milestone,  int? milestoneNumber)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Issue() when $default != null:
return $default(_that.number,_that.url,_that.state,_that.title,_that.body,_that.milestone,_that.milestoneNumber);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int number,  String url,  String state,  String title,  String body,  String? milestone,  int? milestoneNumber)  $default,) {final _that = this;
switch (_that) {
case _Issue():
return $default(_that.number,_that.url,_that.state,_that.title,_that.body,_that.milestone,_that.milestoneNumber);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int number,  String url,  String state,  String title,  String body,  String? milestone,  int? milestoneNumber)?  $default,) {final _that = this;
switch (_that) {
case _Issue() when $default != null:
return $default(_that.number,_that.url,_that.state,_that.title,_that.body,_that.milestone,_that.milestoneNumber);case _:
  return null;

}
}

}

/// @nodoc


class _Issue extends Issue {
  const _Issue(this.number, this.url, this.state, {this.title = '', this.body = '', this.milestone, this.milestoneNumber}): super._();
  

@override final  int number;
@override final  String url;
/// `OPEN` or `CLOSED`.
@override final  String state;
@override@JsonKey() final  String title;
@override@JsonKey() final  String body;
/// The milestone's title, null when the issue has none.
@override final  String? milestone;
@override final  int? milestoneNumber;

/// Create a copy of Issue
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$IssueCopyWith<_Issue> get copyWith => __$IssueCopyWithImpl<_Issue>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Issue&&(identical(other.number, number) || other.number == number)&&(identical(other.url, url) || other.url == url)&&(identical(other.state, state) || other.state == state)&&(identical(other.title, title) || other.title == title)&&(identical(other.body, body) || other.body == body)&&(identical(other.milestone, milestone) || other.milestone == milestone)&&(identical(other.milestoneNumber, milestoneNumber) || other.milestoneNumber == milestoneNumber));
}


@override
int get hashCode {
    return Object.hash(runtimeType,number,url,state,title,body,milestone,milestoneNumber);
}

@override
String toString() {
    return 'Issue(number: $number, url: $url, state: $state, title: $title, body: $body, milestone: $milestone, milestoneNumber: $milestoneNumber)';
}


}

/// @nodoc
abstract mixin class _$IssueCopyWith<$Res> implements $IssueCopyWith<$Res> {
  factory _$IssueCopyWith(_Issue value, $Res Function(_Issue) _then) = __$IssueCopyWithImpl;
@override @useResult
$Res call({
 int number, String url, String state, String title, String body, String? milestone, int? milestoneNumber
});




}
/// @nodoc
class __$IssueCopyWithImpl<$Res>
    implements _$IssueCopyWith<$Res> {
  __$IssueCopyWithImpl(this._self, this._then);

  final _Issue _self;
  final $Res Function(_Issue) _then;

/// Create a copy of Issue
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? number = null,Object? url = null,Object? state = null,Object? title = null,Object? body = null,Object? milestone = freezed,Object? milestoneNumber = freezed,}) {
  return _then(_Issue(
null == number ? _self.number : number // ignore: cast_nullable_to_non_nullable
as int,null == url ? _self.url : url // ignore: cast_nullable_to_non_nullable
as String,null == state ? _self.state : state // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,body: null == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String,milestone: freezed == milestone ? _self.milestone : milestone // ignore: cast_nullable_to_non_nullable
as String?,milestoneNumber: freezed == milestoneNumber ? _self.milestoneNumber : milestoneNumber // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}


}

/// @nodoc
mixin _$Milestone {

 int get number; String get title; String get description;/// Midnight UTC of the due date; compare by date only.
 DateTime? get dueOn; bool get open;
/// Create a copy of Milestone
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MilestoneCopyWith<Milestone> get copyWith => _$MilestoneCopyWithImpl<Milestone>(this as Milestone, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as Milestone;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Milestone&&(identical(other.number, _this.number) || other.number == _this.number)&&(identical(other.title, _this.title) || other.title == _this.title)&&(identical(other.description, _this.description) || other.description == _this.description)&&(identical(other.dueOn, _this.dueOn) || other.dueOn == _this.dueOn)&&(identical(other.open, _this.open) || other.open == _this.open));
}


@override
int get hashCode {
  final _this = this as Milestone;
  return Object.hash(runtimeType,_this.number,_this.title,_this.description,_this.dueOn,_this.open);
}

@override
String toString() {
  final _this = this as Milestone;
  return 'Milestone(number: ${_this.number}, title: ${_this.title}, description: ${_this.description}, dueOn: ${_this.dueOn}, open: ${_this.open})';
}


}

/// @nodoc
abstract mixin class $MilestoneCopyWith<$Res>  {
  factory $MilestoneCopyWith(Milestone value, $Res Function(Milestone) _then) = _$MilestoneCopyWithImpl;
@useResult
$Res call({
 int number, String title, String description, DateTime? dueOn, bool open
});




}
/// @nodoc
class _$MilestoneCopyWithImpl<$Res>
    implements $MilestoneCopyWith<$Res> {
  _$MilestoneCopyWithImpl(this._self, this._then);

  final Milestone _self;
  final $Res Function(Milestone) _then;

/// Create a copy of Milestone
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? number = null,Object? title = null,Object? description = null,Object? dueOn = freezed,Object? open = null,}) {
  return _then(Milestone(
null == number ? _self.number : number // ignore: cast_nullable_to_non_nullable
as int,null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,description: null == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String,dueOn: freezed == dueOn ? _self.dueOn : dueOn // ignore: cast_nullable_to_non_nullable
as DateTime?,open: null == open ? _self.open : open // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [Milestone].
extension MilestonePatterns on Milestone {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Milestone value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Milestone() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Milestone value)  $default,){
final _that = this;
switch (_that) {
case _Milestone():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Milestone value)?  $default,){
final _that = this;
switch (_that) {
case _Milestone() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int number,  String title,  String description,  DateTime? dueOn,  bool open)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Milestone() when $default != null:
return $default(_that.number,_that.title,_that.description,_that.dueOn,_that.open);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int number,  String title,  String description,  DateTime? dueOn,  bool open)  $default,) {final _that = this;
switch (_that) {
case _Milestone():
return $default(_that.number,_that.title,_that.description,_that.dueOn,_that.open);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int number,  String title,  String description,  DateTime? dueOn,  bool open)?  $default,) {final _that = this;
switch (_that) {
case _Milestone() when $default != null:
return $default(_that.number,_that.title,_that.description,_that.dueOn,_that.open);case _:
  return null;

}
}

}

/// @nodoc


class _Milestone implements Milestone {
  const _Milestone(this.number, this.title, {this.description = '', this.dueOn, this.open = true});
  

@override final  int number;
@override final  String title;
@override@JsonKey() final  String description;
/// Midnight UTC of the due date; compare by date only.
@override final  DateTime? dueOn;
@override@JsonKey() final  bool open;

/// Create a copy of Milestone
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$MilestoneCopyWith<_Milestone> get copyWith => __$MilestoneCopyWithImpl<_Milestone>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Milestone&&(identical(other.number, number) || other.number == number)&&(identical(other.title, title) || other.title == title)&&(identical(other.description, description) || other.description == description)&&(identical(other.dueOn, dueOn) || other.dueOn == dueOn)&&(identical(other.open, open) || other.open == open));
}


@override
int get hashCode {
    return Object.hash(runtimeType,number,title,description,dueOn,open);
}

@override
String toString() {
    return 'Milestone(number: $number, title: $title, description: $description, dueOn: $dueOn, open: $open)';
}


}

/// @nodoc
abstract mixin class _$MilestoneCopyWith<$Res> implements $MilestoneCopyWith<$Res> {
  factory _$MilestoneCopyWith(_Milestone value, $Res Function(_Milestone) _then) = __$MilestoneCopyWithImpl;
@override @useResult
$Res call({
 int number, String title, String description, DateTime? dueOn, bool open
});




}
/// @nodoc
class __$MilestoneCopyWithImpl<$Res>
    implements _$MilestoneCopyWith<$Res> {
  __$MilestoneCopyWithImpl(this._self, this._then);

  final _Milestone _self;
  final $Res Function(_Milestone) _then;

/// Create a copy of Milestone
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? number = null,Object? title = null,Object? description = null,Object? dueOn = freezed,Object? open = null,}) {
  return _then(_Milestone(
null == number ? _self.number : number // ignore: cast_nullable_to_non_nullable
as int,null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,description: null == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String,dueOn: freezed == dueOn ? _self.dueOn : dueOn // ignore: cast_nullable_to_non_nullable
as DateTime?,open: null == open ? _self.open : open // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc
mixin _$ReviewComment {

 String get path; int get line; String get body;
/// Create a copy of ReviewComment
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ReviewCommentCopyWith<ReviewComment> get copyWith => _$ReviewCommentCopyWithImpl<ReviewComment>(this as ReviewComment, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as ReviewComment;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ReviewComment&&(identical(other.path, _this.path) || other.path == _this.path)&&(identical(other.line, _this.line) || other.line == _this.line)&&(identical(other.body, _this.body) || other.body == _this.body));
}


@override
int get hashCode {
  final _this = this as ReviewComment;
  return Object.hash(runtimeType,_this.path,_this.line,_this.body);
}

@override
String toString() {
  final _this = this as ReviewComment;
  return 'ReviewComment(path: ${_this.path}, line: ${_this.line}, body: ${_this.body})';
}


}

/// @nodoc
abstract mixin class $ReviewCommentCopyWith<$Res>  {
  factory $ReviewCommentCopyWith(ReviewComment value, $Res Function(ReviewComment) _then) = _$ReviewCommentCopyWithImpl;
@useResult
$Res call({
 String path, int line, String body
});




}
/// @nodoc
class _$ReviewCommentCopyWithImpl<$Res>
    implements $ReviewCommentCopyWith<$Res> {
  _$ReviewCommentCopyWithImpl(this._self, this._then);

  final ReviewComment _self;
  final $Res Function(ReviewComment) _then;

/// Create a copy of ReviewComment
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? path = null,Object? line = null,Object? body = null,}) {
  return _then(ReviewComment(
null == path ? _self.path : path // ignore: cast_nullable_to_non_nullable
as String,null == line ? _self.line : line // ignore: cast_nullable_to_non_nullable
as int,null == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [ReviewComment].
extension ReviewCommentPatterns on ReviewComment {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ReviewComment value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ReviewComment() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ReviewComment value)  $default,){
final _that = this;
switch (_that) {
case _ReviewComment():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ReviewComment value)?  $default,){
final _that = this;
switch (_that) {
case _ReviewComment() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String path,  int line,  String body)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ReviewComment() when $default != null:
return $default(_that.path,_that.line,_that.body);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String path,  int line,  String body)  $default,) {final _that = this;
switch (_that) {
case _ReviewComment():
return $default(_that.path,_that.line,_that.body);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String path,  int line,  String body)?  $default,) {final _that = this;
switch (_that) {
case _ReviewComment() when $default != null:
return $default(_that.path,_that.line,_that.body);case _:
  return null;

}
}

}

/// @nodoc


class _ReviewComment implements ReviewComment {
  const _ReviewComment(this.path, this.line, this.body);
  

@override final  String path;
@override final  int line;
@override final  String body;

/// Create a copy of ReviewComment
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ReviewCommentCopyWith<_ReviewComment> get copyWith => __$ReviewCommentCopyWithImpl<_ReviewComment>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ReviewComment&&(identical(other.path, path) || other.path == path)&&(identical(other.line, line) || other.line == line)&&(identical(other.body, body) || other.body == body));
}


@override
int get hashCode {
    return Object.hash(runtimeType,path,line,body);
}

@override
String toString() {
    return 'ReviewComment(path: $path, line: $line, body: $body)';
}


}

/// @nodoc
abstract mixin class _$ReviewCommentCopyWith<$Res> implements $ReviewCommentCopyWith<$Res> {
  factory _$ReviewCommentCopyWith(_ReviewComment value, $Res Function(_ReviewComment) _then) = __$ReviewCommentCopyWithImpl;
@override @useResult
$Res call({
 String path, int line, String body
});




}
/// @nodoc
class __$ReviewCommentCopyWithImpl<$Res>
    implements _$ReviewCommentCopyWith<$Res> {
  __$ReviewCommentCopyWithImpl(this._self, this._then);

  final _ReviewComment _self;
  final $Res Function(_ReviewComment) _then;

/// Create a copy of ReviewComment
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? path = null,Object? line = null,Object? body = null,}) {
  return _then(_ReviewComment(
null == path ? _self.path : path // ignore: cast_nullable_to_non_nullable
as String,null == line ? _self.line : line // ignore: cast_nullable_to_non_nullable
as int,null == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

// dart format on
