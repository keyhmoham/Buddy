// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'music_library.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$MusicLibraryState {

/// The newest music of every chat and space looked through, newest first.
 List<MusicTrack> get tracks;/// How many chats and spaces were looked through, and how many there are.
 int get looked; int get places;/// A batch is being read.
 bool get busy;/// How many of the places could not be read (a network that was busy or signed out).
 int get failed;
/// Create a copy of MusicLibraryState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MusicLibraryStateCopyWith<MusicLibraryState> get copyWith => _$MusicLibraryStateCopyWithImpl<MusicLibraryState>(this as MusicLibraryState, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is MusicLibraryState&&const DeepCollectionEquality().equals(other.tracks, tracks)&&(identical(other.looked, looked) || other.looked == looked)&&(identical(other.places, places) || other.places == places)&&(identical(other.busy, busy) || other.busy == busy)&&(identical(other.failed, failed) || other.failed == failed));
}


@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(tracks),looked,places,busy,failed);

@override
String toString() {
  return 'MusicLibraryState(tracks: $tracks, looked: $looked, places: $places, busy: $busy, failed: $failed)';
}


}

/// @nodoc
abstract mixin class $MusicLibraryStateCopyWith<$Res>  {
  factory $MusicLibraryStateCopyWith(MusicLibraryState value, $Res Function(MusicLibraryState) _then) = _$MusicLibraryStateCopyWithImpl;
@useResult
$Res call({
 List<MusicTrack> tracks, int looked, int places, bool busy, int failed
});




}
/// @nodoc
class _$MusicLibraryStateCopyWithImpl<$Res>
    implements $MusicLibraryStateCopyWith<$Res> {
  _$MusicLibraryStateCopyWithImpl(this._self, this._then);

  final MusicLibraryState _self;
  final $Res Function(MusicLibraryState) _then;

/// Create a copy of MusicLibraryState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? tracks = null,Object? looked = null,Object? places = null,Object? busy = null,Object? failed = null,}) {
  return _then(_self.copyWith(
tracks: null == tracks ? _self.tracks : tracks // ignore: cast_nullable_to_non_nullable
as List<MusicTrack>,looked: null == looked ? _self.looked : looked // ignore: cast_nullable_to_non_nullable
as int,places: null == places ? _self.places : places // ignore: cast_nullable_to_non_nullable
as int,busy: null == busy ? _self.busy : busy // ignore: cast_nullable_to_non_nullable
as bool,failed: null == failed ? _self.failed : failed // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [MusicLibraryState].
extension MusicLibraryStatePatterns on MusicLibraryState {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _MusicLibraryState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _MusicLibraryState() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _MusicLibraryState value)  $default,){
final _that = this;
switch (_that) {
case _MusicLibraryState():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _MusicLibraryState value)?  $default,){
final _that = this;
switch (_that) {
case _MusicLibraryState() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( List<MusicTrack> tracks,  int looked,  int places,  bool busy,  int failed)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _MusicLibraryState() when $default != null:
return $default(_that.tracks,_that.looked,_that.places,_that.busy,_that.failed);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( List<MusicTrack> tracks,  int looked,  int places,  bool busy,  int failed)  $default,) {final _that = this;
switch (_that) {
case _MusicLibraryState():
return $default(_that.tracks,_that.looked,_that.places,_that.busy,_that.failed);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( List<MusicTrack> tracks,  int looked,  int places,  bool busy,  int failed)?  $default,) {final _that = this;
switch (_that) {
case _MusicLibraryState() when $default != null:
return $default(_that.tracks,_that.looked,_that.places,_that.busy,_that.failed);case _:
  return null;

}
}

}

/// @nodoc


class _MusicLibraryState implements MusicLibraryState {
  const _MusicLibraryState({final  List<MusicTrack> tracks = const [], this.looked = 0, this.places = 0, this.busy = true, this.failed = 0}): _tracks = tracks;
  

/// The newest music of every chat and space looked through, newest first.
 final  List<MusicTrack> _tracks;
/// The newest music of every chat and space looked through, newest first.
@override@JsonKey() List<MusicTrack> get tracks {
  if (_tracks is EqualUnmodifiableListView) return _tracks;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_tracks);
}

/// How many chats and spaces were looked through, and how many there are.
@override@JsonKey() final  int looked;
@override@JsonKey() final  int places;
/// A batch is being read.
@override@JsonKey() final  bool busy;
/// How many of the places could not be read (a network that was busy or signed out).
@override@JsonKey() final  int failed;

/// Create a copy of MusicLibraryState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$MusicLibraryStateCopyWith<_MusicLibraryState> get copyWith => __$MusicLibraryStateCopyWithImpl<_MusicLibraryState>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _MusicLibraryState&&const DeepCollectionEquality().equals(other._tracks, _tracks)&&(identical(other.looked, looked) || other.looked == looked)&&(identical(other.places, places) || other.places == places)&&(identical(other.busy, busy) || other.busy == busy)&&(identical(other.failed, failed) || other.failed == failed));
}


@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(_tracks),looked,places,busy,failed);

@override
String toString() {
  return 'MusicLibraryState(tracks: $tracks, looked: $looked, places: $places, busy: $busy, failed: $failed)';
}


}

/// @nodoc
abstract mixin class _$MusicLibraryStateCopyWith<$Res> implements $MusicLibraryStateCopyWith<$Res> {
  factory _$MusicLibraryStateCopyWith(_MusicLibraryState value, $Res Function(_MusicLibraryState) _then) = __$MusicLibraryStateCopyWithImpl;
@override @useResult
$Res call({
 List<MusicTrack> tracks, int looked, int places, bool busy, int failed
});




}
/// @nodoc
class __$MusicLibraryStateCopyWithImpl<$Res>
    implements _$MusicLibraryStateCopyWith<$Res> {
  __$MusicLibraryStateCopyWithImpl(this._self, this._then);

  final _MusicLibraryState _self;
  final $Res Function(_MusicLibraryState) _then;

/// Create a copy of MusicLibraryState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? tracks = null,Object? looked = null,Object? places = null,Object? busy = null,Object? failed = null,}) {
  return _then(_MusicLibraryState(
tracks: null == tracks ? _self._tracks : tracks // ignore: cast_nullable_to_non_nullable
as List<MusicTrack>,looked: null == looked ? _self.looked : looked // ignore: cast_nullable_to_non_nullable
as int,places: null == places ? _self.places : places // ignore: cast_nullable_to_non_nullable
as int,busy: null == busy ? _self.busy : busy // ignore: cast_nullable_to_non_nullable
as bool,failed: null == failed ? _self.failed : failed // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

// dart format on
