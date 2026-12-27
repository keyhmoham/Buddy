// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'following_feed.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$FeedSource {

 List<SocialPost> get posts;/// How many the node has sent: where the next page starts.
 int get read; bool get more;
/// Create a copy of FeedSource
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FeedSourceCopyWith<FeedSource> get copyWith => _$FeedSourceCopyWithImpl<FeedSource>(this as FeedSource, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FeedSource&&const DeepCollectionEquality().equals(other.posts, posts)&&(identical(other.read, read) || other.read == read)&&(identical(other.more, more) || other.more == more));
}


@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(posts),read,more);

@override
String toString() {
  return 'FeedSource(posts: $posts, read: $read, more: $more)';
}


}

/// @nodoc
abstract mixin class $FeedSourceCopyWith<$Res>  {
  factory $FeedSourceCopyWith(FeedSource value, $Res Function(FeedSource) _then) = _$FeedSourceCopyWithImpl;
@useResult
$Res call({
 List<SocialPost> posts, int read, bool more
});




}
/// @nodoc
class _$FeedSourceCopyWithImpl<$Res>
    implements $FeedSourceCopyWith<$Res> {
  _$FeedSourceCopyWithImpl(this._self, this._then);

  final FeedSource _self;
  final $Res Function(FeedSource) _then;

/// Create a copy of FeedSource
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? posts = null,Object? read = null,Object? more = null,}) {
  return _then(_self.copyWith(
posts: null == posts ? _self.posts : posts // ignore: cast_nullable_to_non_nullable
as List<SocialPost>,read: null == read ? _self.read : read // ignore: cast_nullable_to_non_nullable
as int,more: null == more ? _self.more : more // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [FeedSource].
extension FeedSourcePatterns on FeedSource {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _FeedSource value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _FeedSource() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _FeedSource value)  $default,){
final _that = this;
switch (_that) {
case _FeedSource():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _FeedSource value)?  $default,){
final _that = this;
switch (_that) {
case _FeedSource() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( List<SocialPost> posts,  int read,  bool more)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _FeedSource() when $default != null:
return $default(_that.posts,_that.read,_that.more);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( List<SocialPost> posts,  int read,  bool more)  $default,) {final _that = this;
switch (_that) {
case _FeedSource():
return $default(_that.posts,_that.read,_that.more);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( List<SocialPost> posts,  int read,  bool more)?  $default,) {final _that = this;
switch (_that) {
case _FeedSource() when $default != null:
return $default(_that.posts,_that.read,_that.more);case _:
  return null;

}
}

}

/// @nodoc


class _FeedSource extends FeedSource {
  const _FeedSource({final  List<SocialPost> posts = const [], this.read = 0, this.more = true}): _posts = posts,super._();
  

 final  List<SocialPost> _posts;
@override@JsonKey() List<SocialPost> get posts {
  if (_posts is EqualUnmodifiableListView) return _posts;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_posts);
}

/// How many the node has sent: where the next page starts.
@override@JsonKey() final  int read;
@override@JsonKey() final  bool more;

/// Create a copy of FeedSource
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$FeedSourceCopyWith<_FeedSource> get copyWith => __$FeedSourceCopyWithImpl<_FeedSource>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _FeedSource&&const DeepCollectionEquality().equals(other._posts, _posts)&&(identical(other.read, read) || other.read == read)&&(identical(other.more, more) || other.more == more));
}


@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(_posts),read,more);

@override
String toString() {
  return 'FeedSource(posts: $posts, read: $read, more: $more)';
}


}

/// @nodoc
abstract mixin class _$FeedSourceCopyWith<$Res> implements $FeedSourceCopyWith<$Res> {
  factory _$FeedSourceCopyWith(_FeedSource value, $Res Function(_FeedSource) _then) = __$FeedSourceCopyWithImpl;
@override @useResult
$Res call({
 List<SocialPost> posts, int read, bool more
});




}
/// @nodoc
class __$FeedSourceCopyWithImpl<$Res>
    implements _$FeedSourceCopyWith<$Res> {
  __$FeedSourceCopyWithImpl(this._self, this._then);

  final _FeedSource _self;
  final $Res Function(_FeedSource) _then;

/// Create a copy of FeedSource
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? posts = null,Object? read = null,Object? more = null,}) {
  return _then(_FeedSource(
posts: null == posts ? _self._posts : posts // ignore: cast_nullable_to_non_nullable
as List<SocialPost>,read: null == read ? _self.read : read // ignore: cast_nullable_to_non_nullable
as int,more: null == more ? _self.more : more // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc
mixin _$FollowingFeed {

 FeedSource get followed; FeedSource get spaces; Map<String, String> get spaceNames; bool get loading; bool get loadingMore;
/// Create a copy of FollowingFeed
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FollowingFeedCopyWith<FollowingFeed> get copyWith => _$FollowingFeedCopyWithImpl<FollowingFeed>(this as FollowingFeed, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FollowingFeed&&(identical(other.followed, followed) || other.followed == followed)&&(identical(other.spaces, spaces) || other.spaces == spaces)&&const DeepCollectionEquality().equals(other.spaceNames, spaceNames)&&(identical(other.loading, loading) || other.loading == loading)&&(identical(other.loadingMore, loadingMore) || other.loadingMore == loadingMore));
}


@override
int get hashCode => Object.hash(runtimeType,followed,spaces,const DeepCollectionEquality().hash(spaceNames),loading,loadingMore);

@override
String toString() {
  return 'FollowingFeed(followed: $followed, spaces: $spaces, spaceNames: $spaceNames, loading: $loading, loadingMore: $loadingMore)';
}


}

/// @nodoc
abstract mixin class $FollowingFeedCopyWith<$Res>  {
  factory $FollowingFeedCopyWith(FollowingFeed value, $Res Function(FollowingFeed) _then) = _$FollowingFeedCopyWithImpl;
@useResult
$Res call({
 FeedSource followed, FeedSource spaces, Map<String, String> spaceNames, bool loading, bool loadingMore
});


$FeedSourceCopyWith<$Res> get followed;$FeedSourceCopyWith<$Res> get spaces;

}
/// @nodoc
class _$FollowingFeedCopyWithImpl<$Res>
    implements $FollowingFeedCopyWith<$Res> {
  _$FollowingFeedCopyWithImpl(this._self, this._then);

  final FollowingFeed _self;
  final $Res Function(FollowingFeed) _then;

/// Create a copy of FollowingFeed
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? followed = null,Object? spaces = null,Object? spaceNames = null,Object? loading = null,Object? loadingMore = null,}) {
  return _then(_self.copyWith(
followed: null == followed ? _self.followed : followed // ignore: cast_nullable_to_non_nullable
as FeedSource,spaces: null == spaces ? _self.spaces : spaces // ignore: cast_nullable_to_non_nullable
as FeedSource,spaceNames: null == spaceNames ? _self.spaceNames : spaceNames // ignore: cast_nullable_to_non_nullable
as Map<String, String>,loading: null == loading ? _self.loading : loading // ignore: cast_nullable_to_non_nullable
as bool,loadingMore: null == loadingMore ? _self.loadingMore : loadingMore // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}
/// Create a copy of FollowingFeed
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$FeedSourceCopyWith<$Res> get followed {
  
  return $FeedSourceCopyWith<$Res>(_self.followed, (value) {
    return _then(_self.copyWith(followed: value));
  });
}/// Create a copy of FollowingFeed
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$FeedSourceCopyWith<$Res> get spaces {
  
  return $FeedSourceCopyWith<$Res>(_self.spaces, (value) {
    return _then(_self.copyWith(spaces: value));
  });
}
}


/// Adds pattern-matching-related methods to [FollowingFeed].
extension FollowingFeedPatterns on FollowingFeed {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _FollowingFeed value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _FollowingFeed() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _FollowingFeed value)  $default,){
final _that = this;
switch (_that) {
case _FollowingFeed():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _FollowingFeed value)?  $default,){
final _that = this;
switch (_that) {
case _FollowingFeed() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( FeedSource followed,  FeedSource spaces,  Map<String, String> spaceNames,  bool loading,  bool loadingMore)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _FollowingFeed() when $default != null:
return $default(_that.followed,_that.spaces,_that.spaceNames,_that.loading,_that.loadingMore);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( FeedSource followed,  FeedSource spaces,  Map<String, String> spaceNames,  bool loading,  bool loadingMore)  $default,) {final _that = this;
switch (_that) {
case _FollowingFeed():
return $default(_that.followed,_that.spaces,_that.spaceNames,_that.loading,_that.loadingMore);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( FeedSource followed,  FeedSource spaces,  Map<String, String> spaceNames,  bool loading,  bool loadingMore)?  $default,) {final _that = this;
switch (_that) {
case _FollowingFeed() when $default != null:
return $default(_that.followed,_that.spaces,_that.spaceNames,_that.loading,_that.loadingMore);case _:
  return null;

}
}

}

/// @nodoc


class _FollowingFeed extends FollowingFeed {
  const _FollowingFeed({this.followed = const FeedSource(), this.spaces = const FeedSource(), final  Map<String, String> spaceNames = const {}, this.loading = false, this.loadingMore = false}): _spaceNames = spaceNames,super._();
  

@override@JsonKey() final  FeedSource followed;
@override@JsonKey() final  FeedSource spaces;
 final  Map<String, String> _spaceNames;
@override@JsonKey() Map<String, String> get spaceNames {
  if (_spaceNames is EqualUnmodifiableMapView) return _spaceNames;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_spaceNames);
}

@override@JsonKey() final  bool loading;
@override@JsonKey() final  bool loadingMore;

/// Create a copy of FollowingFeed
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$FollowingFeedCopyWith<_FollowingFeed> get copyWith => __$FollowingFeedCopyWithImpl<_FollowingFeed>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _FollowingFeed&&(identical(other.followed, followed) || other.followed == followed)&&(identical(other.spaces, spaces) || other.spaces == spaces)&&const DeepCollectionEquality().equals(other._spaceNames, _spaceNames)&&(identical(other.loading, loading) || other.loading == loading)&&(identical(other.loadingMore, loadingMore) || other.loadingMore == loadingMore));
}


@override
int get hashCode => Object.hash(runtimeType,followed,spaces,const DeepCollectionEquality().hash(_spaceNames),loading,loadingMore);

@override
String toString() {
  return 'FollowingFeed(followed: $followed, spaces: $spaces, spaceNames: $spaceNames, loading: $loading, loadingMore: $loadingMore)';
}


}

/// @nodoc
abstract mixin class _$FollowingFeedCopyWith<$Res> implements $FollowingFeedCopyWith<$Res> {
  factory _$FollowingFeedCopyWith(_FollowingFeed value, $Res Function(_FollowingFeed) _then) = __$FollowingFeedCopyWithImpl;
@override @useResult
$Res call({
 FeedSource followed, FeedSource spaces, Map<String, String> spaceNames, bool loading, bool loadingMore
});


@override $FeedSourceCopyWith<$Res> get followed;@override $FeedSourceCopyWith<$Res> get spaces;

}
/// @nodoc
class __$FollowingFeedCopyWithImpl<$Res>
    implements _$FollowingFeedCopyWith<$Res> {
  __$FollowingFeedCopyWithImpl(this._self, this._then);

  final _FollowingFeed _self;
  final $Res Function(_FollowingFeed) _then;

/// Create a copy of FollowingFeed
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? followed = null,Object? spaces = null,Object? spaceNames = null,Object? loading = null,Object? loadingMore = null,}) {
  return _then(_FollowingFeed(
followed: null == followed ? _self.followed : followed // ignore: cast_nullable_to_non_nullable
as FeedSource,spaces: null == spaces ? _self.spaces : spaces // ignore: cast_nullable_to_non_nullable
as FeedSource,spaceNames: null == spaceNames ? _self._spaceNames : spaceNames // ignore: cast_nullable_to_non_nullable
as Map<String, String>,loading: null == loading ? _self.loading : loading // ignore: cast_nullable_to_non_nullable
as bool,loadingMore: null == loadingMore ? _self.loadingMore : loadingMore // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

/// Create a copy of FollowingFeed
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$FeedSourceCopyWith<$Res> get followed {
  
  return $FeedSourceCopyWith<$Res>(_self.followed, (value) {
    return _then(_self.copyWith(followed: value));
  });
}/// Create a copy of FollowingFeed
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$FeedSourceCopyWith<$Res> get spaces {
  
  return $FeedSourceCopyWith<$Res>(_self.spaces, (value) {
    return _then(_self.copyWith(spaces: value));
  });
}
}

// dart format on
