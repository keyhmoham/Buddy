// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'room_work.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$RoomWork implements DiagnosticableTreeMixin {

 List<WorkRun> get live;/// What waits to run.
 List<WorkRun> get queued;/// What ran, newest first.
 List<WorkEntry> get history;/// What the agents wait for the person to answer.
 List<AgentQuestion> get questions;/// Who works now, and the answer each is writing.
 List<LiveActivity> get activity;/// The work is being stopped.
 bool get stopping;/// Runs whose trouble the person has put away.
 Set<String> get dismissed;
/// Create a copy of RoomWork
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RoomWorkCopyWith<RoomWork> get copyWith => _$RoomWorkCopyWithImpl<RoomWork>(this as RoomWork, _$identity);


@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  properties
    ..add(DiagnosticsProperty('type', 'RoomWork'))
    ..add(DiagnosticsProperty('live', live))..add(DiagnosticsProperty('queued', queued))..add(DiagnosticsProperty('history', history))..add(DiagnosticsProperty('questions', questions))..add(DiagnosticsProperty('activity', activity))..add(DiagnosticsProperty('stopping', stopping))..add(DiagnosticsProperty('dismissed', dismissed));
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is RoomWork&&const DeepCollectionEquality().equals(other.live, live)&&const DeepCollectionEquality().equals(other.queued, queued)&&const DeepCollectionEquality().equals(other.history, history)&&const DeepCollectionEquality().equals(other.questions, questions)&&const DeepCollectionEquality().equals(other.activity, activity)&&(identical(other.stopping, stopping) || other.stopping == stopping)&&const DeepCollectionEquality().equals(other.dismissed, dismissed));
}


@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(live),const DeepCollectionEquality().hash(queued),const DeepCollectionEquality().hash(history),const DeepCollectionEquality().hash(questions),const DeepCollectionEquality().hash(activity),stopping,const DeepCollectionEquality().hash(dismissed));

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  return 'RoomWork(live: $live, queued: $queued, history: $history, questions: $questions, activity: $activity, stopping: $stopping, dismissed: $dismissed)';
}


}

/// @nodoc
abstract mixin class $RoomWorkCopyWith<$Res>  {
  factory $RoomWorkCopyWith(RoomWork value, $Res Function(RoomWork) _then) = _$RoomWorkCopyWithImpl;
@useResult
$Res call({
 List<WorkRun> live, List<WorkRun> queued, List<WorkEntry> history, List<AgentQuestion> questions, List<LiveActivity> activity, bool stopping, Set<String> dismissed
});




}
/// @nodoc
class _$RoomWorkCopyWithImpl<$Res>
    implements $RoomWorkCopyWith<$Res> {
  _$RoomWorkCopyWithImpl(this._self, this._then);

  final RoomWork _self;
  final $Res Function(RoomWork) _then;

/// Create a copy of RoomWork
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? live = null,Object? queued = null,Object? history = null,Object? questions = null,Object? activity = null,Object? stopping = null,Object? dismissed = null,}) {
  return _then(_self.copyWith(
live: null == live ? _self.live : live // ignore: cast_nullable_to_non_nullable
as List<WorkRun>,queued: null == queued ? _self.queued : queued // ignore: cast_nullable_to_non_nullable
as List<WorkRun>,history: null == history ? _self.history : history // ignore: cast_nullable_to_non_nullable
as List<WorkEntry>,questions: null == questions ? _self.questions : questions // ignore: cast_nullable_to_non_nullable
as List<AgentQuestion>,activity: null == activity ? _self.activity : activity // ignore: cast_nullable_to_non_nullable
as List<LiveActivity>,stopping: null == stopping ? _self.stopping : stopping // ignore: cast_nullable_to_non_nullable
as bool,dismissed: null == dismissed ? _self.dismissed : dismissed // ignore: cast_nullable_to_non_nullable
as Set<String>,
  ));
}

}


/// Adds pattern-matching-related methods to [RoomWork].
extension RoomWorkPatterns on RoomWork {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _RoomWork value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _RoomWork() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _RoomWork value)  $default,){
final _that = this;
switch (_that) {
case _RoomWork():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _RoomWork value)?  $default,){
final _that = this;
switch (_that) {
case _RoomWork() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( List<WorkRun> live,  List<WorkRun> queued,  List<WorkEntry> history,  List<AgentQuestion> questions,  List<LiveActivity> activity,  bool stopping,  Set<String> dismissed)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _RoomWork() when $default != null:
return $default(_that.live,_that.queued,_that.history,_that.questions,_that.activity,_that.stopping,_that.dismissed);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( List<WorkRun> live,  List<WorkRun> queued,  List<WorkEntry> history,  List<AgentQuestion> questions,  List<LiveActivity> activity,  bool stopping,  Set<String> dismissed)  $default,) {final _that = this;
switch (_that) {
case _RoomWork():
return $default(_that.live,_that.queued,_that.history,_that.questions,_that.activity,_that.stopping,_that.dismissed);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( List<WorkRun> live,  List<WorkRun> queued,  List<WorkEntry> history,  List<AgentQuestion> questions,  List<LiveActivity> activity,  bool stopping,  Set<String> dismissed)?  $default,) {final _that = this;
switch (_that) {
case _RoomWork() when $default != null:
return $default(_that.live,_that.queued,_that.history,_that.questions,_that.activity,_that.stopping,_that.dismissed);case _:
  return null;

}
}

}

/// @nodoc


class _RoomWork extends RoomWork with DiagnosticableTreeMixin {
  const _RoomWork({final  List<WorkRun> live = const [], final  List<WorkRun> queued = const [], final  List<WorkEntry> history = const [], final  List<AgentQuestion> questions = const [], final  List<LiveActivity> activity = const [], this.stopping = false, final  Set<String> dismissed = const {}}): _live = live,_queued = queued,_history = history,_questions = questions,_activity = activity,_dismissed = dismissed,super._();
  

 final  List<WorkRun> _live;
@override@JsonKey() List<WorkRun> get live {
  if (_live is EqualUnmodifiableListView) return _live;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_live);
}

/// What waits to run.
 final  List<WorkRun> _queued;
/// What waits to run.
@override@JsonKey() List<WorkRun> get queued {
  if (_queued is EqualUnmodifiableListView) return _queued;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_queued);
}

/// What ran, newest first.
 final  List<WorkEntry> _history;
/// What ran, newest first.
@override@JsonKey() List<WorkEntry> get history {
  if (_history is EqualUnmodifiableListView) return _history;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_history);
}

/// What the agents wait for the person to answer.
 final  List<AgentQuestion> _questions;
/// What the agents wait for the person to answer.
@override@JsonKey() List<AgentQuestion> get questions {
  if (_questions is EqualUnmodifiableListView) return _questions;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_questions);
}

/// Who works now, and the answer each is writing.
 final  List<LiveActivity> _activity;
/// Who works now, and the answer each is writing.
@override@JsonKey() List<LiveActivity> get activity {
  if (_activity is EqualUnmodifiableListView) return _activity;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_activity);
}

/// The work is being stopped.
@override@JsonKey() final  bool stopping;
/// Runs whose trouble the person has put away.
 final  Set<String> _dismissed;
/// Runs whose trouble the person has put away.
@override@JsonKey() Set<String> get dismissed {
  if (_dismissed is EqualUnmodifiableSetView) return _dismissed;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableSetView(_dismissed);
}


/// Create a copy of RoomWork
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$RoomWorkCopyWith<_RoomWork> get copyWith => __$RoomWorkCopyWithImpl<_RoomWork>(this, _$identity);


@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  properties
    ..add(DiagnosticsProperty('type', 'RoomWork'))
    ..add(DiagnosticsProperty('live', live))..add(DiagnosticsProperty('queued', queued))..add(DiagnosticsProperty('history', history))..add(DiagnosticsProperty('questions', questions))..add(DiagnosticsProperty('activity', activity))..add(DiagnosticsProperty('stopping', stopping))..add(DiagnosticsProperty('dismissed', dismissed));
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _RoomWork&&const DeepCollectionEquality().equals(other._live, _live)&&const DeepCollectionEquality().equals(other._queued, _queued)&&const DeepCollectionEquality().equals(other._history, _history)&&const DeepCollectionEquality().equals(other._questions, _questions)&&const DeepCollectionEquality().equals(other._activity, _activity)&&(identical(other.stopping, stopping) || other.stopping == stopping)&&const DeepCollectionEquality().equals(other._dismissed, _dismissed));
}


@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(_live),const DeepCollectionEquality().hash(_queued),const DeepCollectionEquality().hash(_history),const DeepCollectionEquality().hash(_questions),const DeepCollectionEquality().hash(_activity),stopping,const DeepCollectionEquality().hash(_dismissed));

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  return 'RoomWork(live: $live, queued: $queued, history: $history, questions: $questions, activity: $activity, stopping: $stopping, dismissed: $dismissed)';
}


}

/// @nodoc
abstract mixin class _$RoomWorkCopyWith<$Res> implements $RoomWorkCopyWith<$Res> {
  factory _$RoomWorkCopyWith(_RoomWork value, $Res Function(_RoomWork) _then) = __$RoomWorkCopyWithImpl;
@override @useResult
$Res call({
 List<WorkRun> live, List<WorkRun> queued, List<WorkEntry> history, List<AgentQuestion> questions, List<LiveActivity> activity, bool stopping, Set<String> dismissed
});




}
/// @nodoc
class __$RoomWorkCopyWithImpl<$Res>
    implements _$RoomWorkCopyWith<$Res> {
  __$RoomWorkCopyWithImpl(this._self, this._then);

  final _RoomWork _self;
  final $Res Function(_RoomWork) _then;

/// Create a copy of RoomWork
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? live = null,Object? queued = null,Object? history = null,Object? questions = null,Object? activity = null,Object? stopping = null,Object? dismissed = null,}) {
  return _then(_RoomWork(
live: null == live ? _self._live : live // ignore: cast_nullable_to_non_nullable
as List<WorkRun>,queued: null == queued ? _self._queued : queued // ignore: cast_nullable_to_non_nullable
as List<WorkRun>,history: null == history ? _self._history : history // ignore: cast_nullable_to_non_nullable
as List<WorkEntry>,questions: null == questions ? _self._questions : questions // ignore: cast_nullable_to_non_nullable
as List<AgentQuestion>,activity: null == activity ? _self._activity : activity // ignore: cast_nullable_to_non_nullable
as List<LiveActivity>,stopping: null == stopping ? _self.stopping : stopping // ignore: cast_nullable_to_non_nullable
as bool,dismissed: null == dismissed ? _self._dismissed : dismissed // ignore: cast_nullable_to_non_nullable
as Set<String>,
  ));
}


}

// dart format on
