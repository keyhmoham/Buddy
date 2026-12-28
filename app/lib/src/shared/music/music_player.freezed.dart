// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'music_player.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$MusicState {

/// What plays, in order: the music of the chat it was started from.
 List<MusicTrack> get queue;/// Where in [queue] the player is, -1 when nothing was started.
 int get index; bool get playing;/// The track is being opened or is buffering.
 bool get loading;/// The track could not be played.
 bool get failed; Duration get length; MusicRepeat get repeat; bool get shuffle; double get speed;/// The name of the chat or room the queue comes from.
 String get sourceTitle;/// The chat or room has older music that is not in [queue] yet.
 bool get hasMore;
/// Create a copy of MusicState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MusicStateCopyWith<MusicState> get copyWith => _$MusicStateCopyWithImpl<MusicState>(this as MusicState, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is MusicState&&const DeepCollectionEquality().equals(other.queue, queue)&&(identical(other.index, index) || other.index == index)&&(identical(other.playing, playing) || other.playing == playing)&&(identical(other.loading, loading) || other.loading == loading)&&(identical(other.failed, failed) || other.failed == failed)&&(identical(other.length, length) || other.length == length)&&(identical(other.repeat, repeat) || other.repeat == repeat)&&(identical(other.shuffle, shuffle) || other.shuffle == shuffle)&&(identical(other.speed, speed) || other.speed == speed)&&(identical(other.sourceTitle, sourceTitle) || other.sourceTitle == sourceTitle)&&(identical(other.hasMore, hasMore) || other.hasMore == hasMore));
}


@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(queue),index,playing,loading,failed,length,repeat,shuffle,speed,sourceTitle,hasMore);

@override
String toString() {
  return 'MusicState(queue: $queue, index: $index, playing: $playing, loading: $loading, failed: $failed, length: $length, repeat: $repeat, shuffle: $shuffle, speed: $speed, sourceTitle: $sourceTitle, hasMore: $hasMore)';
}


}

/// @nodoc
abstract mixin class $MusicStateCopyWith<$Res>  {
  factory $MusicStateCopyWith(MusicState value, $Res Function(MusicState) _then) = _$MusicStateCopyWithImpl;
@useResult
$Res call({
 List<MusicTrack> queue, int index, bool playing, bool loading, bool failed, Duration length, MusicRepeat repeat, bool shuffle, double speed, String sourceTitle, bool hasMore
});




}
/// @nodoc
class _$MusicStateCopyWithImpl<$Res>
    implements $MusicStateCopyWith<$Res> {
  _$MusicStateCopyWithImpl(this._self, this._then);

  final MusicState _self;
  final $Res Function(MusicState) _then;

/// Create a copy of MusicState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? queue = null,Object? index = null,Object? playing = null,Object? loading = null,Object? failed = null,Object? length = null,Object? repeat = null,Object? shuffle = null,Object? speed = null,Object? sourceTitle = null,Object? hasMore = null,}) {
  return _then(_self.copyWith(
queue: null == queue ? _self.queue : queue // ignore: cast_nullable_to_non_nullable
as List<MusicTrack>,index: null == index ? _self.index : index // ignore: cast_nullable_to_non_nullable
as int,playing: null == playing ? _self.playing : playing // ignore: cast_nullable_to_non_nullable
as bool,loading: null == loading ? _self.loading : loading // ignore: cast_nullable_to_non_nullable
as bool,failed: null == failed ? _self.failed : failed // ignore: cast_nullable_to_non_nullable
as bool,length: null == length ? _self.length : length // ignore: cast_nullable_to_non_nullable
as Duration,repeat: null == repeat ? _self.repeat : repeat // ignore: cast_nullable_to_non_nullable
as MusicRepeat,shuffle: null == shuffle ? _self.shuffle : shuffle // ignore: cast_nullable_to_non_nullable
as bool,speed: null == speed ? _self.speed : speed // ignore: cast_nullable_to_non_nullable
as double,sourceTitle: null == sourceTitle ? _self.sourceTitle : sourceTitle // ignore: cast_nullable_to_non_nullable
as String,hasMore: null == hasMore ? _self.hasMore : hasMore // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [MusicState].
extension MusicStatePatterns on MusicState {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _MusicState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _MusicState() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _MusicState value)  $default,){
final _that = this;
switch (_that) {
case _MusicState():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _MusicState value)?  $default,){
final _that = this;
switch (_that) {
case _MusicState() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( List<MusicTrack> queue,  int index,  bool playing,  bool loading,  bool failed,  Duration length,  MusicRepeat repeat,  bool shuffle,  double speed,  String sourceTitle,  bool hasMore)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _MusicState() when $default != null:
return $default(_that.queue,_that.index,_that.playing,_that.loading,_that.failed,_that.length,_that.repeat,_that.shuffle,_that.speed,_that.sourceTitle,_that.hasMore);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( List<MusicTrack> queue,  int index,  bool playing,  bool loading,  bool failed,  Duration length,  MusicRepeat repeat,  bool shuffle,  double speed,  String sourceTitle,  bool hasMore)  $default,) {final _that = this;
switch (_that) {
case _MusicState():
return $default(_that.queue,_that.index,_that.playing,_that.loading,_that.failed,_that.length,_that.repeat,_that.shuffle,_that.speed,_that.sourceTitle,_that.hasMore);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( List<MusicTrack> queue,  int index,  bool playing,  bool loading,  bool failed,  Duration length,  MusicRepeat repeat,  bool shuffle,  double speed,  String sourceTitle,  bool hasMore)?  $default,) {final _that = this;
switch (_that) {
case _MusicState() when $default != null:
return $default(_that.queue,_that.index,_that.playing,_that.loading,_that.failed,_that.length,_that.repeat,_that.shuffle,_that.speed,_that.sourceTitle,_that.hasMore);case _:
  return null;

}
}

}

/// @nodoc


class _MusicState extends MusicState {
  const _MusicState({final  List<MusicTrack> queue = const [], this.index = -1, this.playing = false, this.loading = false, this.failed = false, this.length = Duration.zero, this.repeat = MusicRepeat.off, this.shuffle = false, this.speed = 1.0, this.sourceTitle = '', this.hasMore = false}): _queue = queue,super._();
  

/// What plays, in order: the music of the chat it was started from.
 final  List<MusicTrack> _queue;
/// What plays, in order: the music of the chat it was started from.
@override@JsonKey() List<MusicTrack> get queue {
  if (_queue is EqualUnmodifiableListView) return _queue;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_queue);
}

/// Where in [queue] the player is, -1 when nothing was started.
@override@JsonKey() final  int index;
@override@JsonKey() final  bool playing;
/// The track is being opened or is buffering.
@override@JsonKey() final  bool loading;
/// The track could not be played.
@override@JsonKey() final  bool failed;
@override@JsonKey() final  Duration length;
@override@JsonKey() final  MusicRepeat repeat;
@override@JsonKey() final  bool shuffle;
@override@JsonKey() final  double speed;
/// The name of the chat or room the queue comes from.
@override@JsonKey() final  String sourceTitle;
/// The chat or room has older music that is not in [queue] yet.
@override@JsonKey() final  bool hasMore;

/// Create a copy of MusicState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$MusicStateCopyWith<_MusicState> get copyWith => __$MusicStateCopyWithImpl<_MusicState>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _MusicState&&const DeepCollectionEquality().equals(other._queue, _queue)&&(identical(other.index, index) || other.index == index)&&(identical(other.playing, playing) || other.playing == playing)&&(identical(other.loading, loading) || other.loading == loading)&&(identical(other.failed, failed) || other.failed == failed)&&(identical(other.length, length) || other.length == length)&&(identical(other.repeat, repeat) || other.repeat == repeat)&&(identical(other.shuffle, shuffle) || other.shuffle == shuffle)&&(identical(other.speed, speed) || other.speed == speed)&&(identical(other.sourceTitle, sourceTitle) || other.sourceTitle == sourceTitle)&&(identical(other.hasMore, hasMore) || other.hasMore == hasMore));
}


@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(_queue),index,playing,loading,failed,length,repeat,shuffle,speed,sourceTitle,hasMore);

@override
String toString() {
  return 'MusicState(queue: $queue, index: $index, playing: $playing, loading: $loading, failed: $failed, length: $length, repeat: $repeat, shuffle: $shuffle, speed: $speed, sourceTitle: $sourceTitle, hasMore: $hasMore)';
}


}

/// @nodoc
abstract mixin class _$MusicStateCopyWith<$Res> implements $MusicStateCopyWith<$Res> {
  factory _$MusicStateCopyWith(_MusicState value, $Res Function(_MusicState) _then) = __$MusicStateCopyWithImpl;
@override @useResult
$Res call({
 List<MusicTrack> queue, int index, bool playing, bool loading, bool failed, Duration length, MusicRepeat repeat, bool shuffle, double speed, String sourceTitle, bool hasMore
});




}
/// @nodoc
class __$MusicStateCopyWithImpl<$Res>
    implements _$MusicStateCopyWith<$Res> {
  __$MusicStateCopyWithImpl(this._self, this._then);

  final _MusicState _self;
  final $Res Function(_MusicState) _then;

/// Create a copy of MusicState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? queue = null,Object? index = null,Object? playing = null,Object? loading = null,Object? failed = null,Object? length = null,Object? repeat = null,Object? shuffle = null,Object? speed = null,Object? sourceTitle = null,Object? hasMore = null,}) {
  return _then(_MusicState(
queue: null == queue ? _self._queue : queue // ignore: cast_nullable_to_non_nullable
as List<MusicTrack>,index: null == index ? _self.index : index // ignore: cast_nullable_to_non_nullable
as int,playing: null == playing ? _self.playing : playing // ignore: cast_nullable_to_non_nullable
as bool,loading: null == loading ? _self.loading : loading // ignore: cast_nullable_to_non_nullable
as bool,failed: null == failed ? _self.failed : failed // ignore: cast_nullable_to_non_nullable
as bool,length: null == length ? _self.length : length // ignore: cast_nullable_to_non_nullable
as Duration,repeat: null == repeat ? _self.repeat : repeat // ignore: cast_nullable_to_non_nullable
as MusicRepeat,shuffle: null == shuffle ? _self.shuffle : shuffle // ignore: cast_nullable_to_non_nullable
as bool,speed: null == speed ? _self.speed : speed // ignore: cast_nullable_to_non_nullable
as double,sourceTitle: null == sourceTitle ? _self.sourceTitle : sourceTitle // ignore: cast_nullable_to_non_nullable
as String,hasMore: null == hasMore ? _self.hasMore : hasMore // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

// dart format on
