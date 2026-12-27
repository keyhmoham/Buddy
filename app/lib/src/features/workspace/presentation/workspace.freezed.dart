// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'workspace.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$OpenWorkspace implements DiagnosticableTreeMixin {

/// The name to show until [space] is known.
 String get name; Workspace? get space; List<WorkspaceRoom> get rooms;/// The conversation of the open room; null on the feed of the space.
 ConversationAt? get talk;/// The person's own bots, and the ones that are in the space.
 List<Bot> get bots; List<Bot> get spaceBots;/// Which apps of the space each person connects with an own account, and
/// whether this person has, by bot.
 Map<String, ({String auth, bool connected, String name})> get connections;/// Goes up when the files of the space change.
 int get filesChanged;
/// Create a copy of OpenWorkspace
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$OpenWorkspaceCopyWith<OpenWorkspace> get copyWith => _$OpenWorkspaceCopyWithImpl<OpenWorkspace>(this as OpenWorkspace, _$identity);


@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  properties
    ..add(DiagnosticsProperty('type', 'OpenWorkspace'))
    ..add(DiagnosticsProperty('name', name))..add(DiagnosticsProperty('space', space))..add(DiagnosticsProperty('rooms', rooms))..add(DiagnosticsProperty('talk', talk))..add(DiagnosticsProperty('bots', bots))..add(DiagnosticsProperty('spaceBots', spaceBots))..add(DiagnosticsProperty('connections', connections))..add(DiagnosticsProperty('filesChanged', filesChanged));
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is OpenWorkspace&&(identical(other.name, name) || other.name == name)&&(identical(other.space, space) || other.space == space)&&const DeepCollectionEquality().equals(other.rooms, rooms)&&(identical(other.talk, talk) || other.talk == talk)&&const DeepCollectionEquality().equals(other.bots, bots)&&const DeepCollectionEquality().equals(other.spaceBots, spaceBots)&&const DeepCollectionEquality().equals(other.connections, connections)&&(identical(other.filesChanged, filesChanged) || other.filesChanged == filesChanged));
}


@override
int get hashCode => Object.hash(runtimeType,name,space,const DeepCollectionEquality().hash(rooms),talk,const DeepCollectionEquality().hash(bots),const DeepCollectionEquality().hash(spaceBots),const DeepCollectionEquality().hash(connections),filesChanged);

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  return 'OpenWorkspace(name: $name, space: $space, rooms: $rooms, talk: $talk, bots: $bots, spaceBots: $spaceBots, connections: $connections, filesChanged: $filesChanged)';
}


}

/// @nodoc
abstract mixin class $OpenWorkspaceCopyWith<$Res>  {
  factory $OpenWorkspaceCopyWith(OpenWorkspace value, $Res Function(OpenWorkspace) _then) = _$OpenWorkspaceCopyWithImpl;
@useResult
$Res call({
 String name, Workspace? space, List<WorkspaceRoom> rooms, ConversationAt? talk, List<Bot> bots, List<Bot> spaceBots, Map<String, ({String auth, bool connected, String name})> connections, int filesChanged
});




}
/// @nodoc
class _$OpenWorkspaceCopyWithImpl<$Res>
    implements $OpenWorkspaceCopyWith<$Res> {
  _$OpenWorkspaceCopyWithImpl(this._self, this._then);

  final OpenWorkspace _self;
  final $Res Function(OpenWorkspace) _then;

/// Create a copy of OpenWorkspace
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? name = null,Object? space = freezed,Object? rooms = null,Object? talk = freezed,Object? bots = null,Object? spaceBots = null,Object? connections = null,Object? filesChanged = null,}) {
  return _then(_self.copyWith(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,space: freezed == space ? _self.space : space // ignore: cast_nullable_to_non_nullable
as Workspace?,rooms: null == rooms ? _self.rooms : rooms // ignore: cast_nullable_to_non_nullable
as List<WorkspaceRoom>,talk: freezed == talk ? _self.talk : talk // ignore: cast_nullable_to_non_nullable
as ConversationAt?,bots: null == bots ? _self.bots : bots // ignore: cast_nullable_to_non_nullable
as List<Bot>,spaceBots: null == spaceBots ? _self.spaceBots : spaceBots // ignore: cast_nullable_to_non_nullable
as List<Bot>,connections: null == connections ? _self.connections : connections // ignore: cast_nullable_to_non_nullable
as Map<String, ({String auth, bool connected, String name})>,filesChanged: null == filesChanged ? _self.filesChanged : filesChanged // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [OpenWorkspace].
extension OpenWorkspacePatterns on OpenWorkspace {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _OpenWorkspace value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _OpenWorkspace() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _OpenWorkspace value)  $default,){
final _that = this;
switch (_that) {
case _OpenWorkspace():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _OpenWorkspace value)?  $default,){
final _that = this;
switch (_that) {
case _OpenWorkspace() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String name,  Workspace? space,  List<WorkspaceRoom> rooms,  ConversationAt? talk,  List<Bot> bots,  List<Bot> spaceBots,  Map<String, ({String auth, bool connected, String name})> connections,  int filesChanged)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _OpenWorkspace() when $default != null:
return $default(_that.name,_that.space,_that.rooms,_that.talk,_that.bots,_that.spaceBots,_that.connections,_that.filesChanged);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String name,  Workspace? space,  List<WorkspaceRoom> rooms,  ConversationAt? talk,  List<Bot> bots,  List<Bot> spaceBots,  Map<String, ({String auth, bool connected, String name})> connections,  int filesChanged)  $default,) {final _that = this;
switch (_that) {
case _OpenWorkspace():
return $default(_that.name,_that.space,_that.rooms,_that.talk,_that.bots,_that.spaceBots,_that.connections,_that.filesChanged);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String name,  Workspace? space,  List<WorkspaceRoom> rooms,  ConversationAt? talk,  List<Bot> bots,  List<Bot> spaceBots,  Map<String, ({String auth, bool connected, String name})> connections,  int filesChanged)?  $default,) {final _that = this;
switch (_that) {
case _OpenWorkspace() when $default != null:
return $default(_that.name,_that.space,_that.rooms,_that.talk,_that.bots,_that.spaceBots,_that.connections,_that.filesChanged);case _:
  return null;

}
}

}

/// @nodoc


class _OpenWorkspace extends OpenWorkspace with DiagnosticableTreeMixin {
  const _OpenWorkspace({required this.name, this.space, final  List<WorkspaceRoom> rooms = const [], this.talk, final  List<Bot> bots = const [], final  List<Bot> spaceBots = const [], final  Map<String, ({String auth, bool connected, String name})> connections = const {}, this.filesChanged = 0}): _rooms = rooms,_bots = bots,_spaceBots = spaceBots,_connections = connections,super._();
  

/// The name to show until [space] is known.
@override final  String name;
@override final  Workspace? space;
 final  List<WorkspaceRoom> _rooms;
@override@JsonKey() List<WorkspaceRoom> get rooms {
  if (_rooms is EqualUnmodifiableListView) return _rooms;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_rooms);
}

/// The conversation of the open room; null on the feed of the space.
@override final  ConversationAt? talk;
/// The person's own bots, and the ones that are in the space.
 final  List<Bot> _bots;
/// The person's own bots, and the ones that are in the space.
@override@JsonKey() List<Bot> get bots {
  if (_bots is EqualUnmodifiableListView) return _bots;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_bots);
}

 final  List<Bot> _spaceBots;
@override@JsonKey() List<Bot> get spaceBots {
  if (_spaceBots is EqualUnmodifiableListView) return _spaceBots;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_spaceBots);
}

/// Which apps of the space each person connects with an own account, and
/// whether this person has, by bot.
 final  Map<String, ({String auth, bool connected, String name})> _connections;
/// Which apps of the space each person connects with an own account, and
/// whether this person has, by bot.
@override@JsonKey() Map<String, ({String auth, bool connected, String name})> get connections {
  if (_connections is EqualUnmodifiableMapView) return _connections;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_connections);
}

/// Goes up when the files of the space change.
@override@JsonKey() final  int filesChanged;

/// Create a copy of OpenWorkspace
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$OpenWorkspaceCopyWith<_OpenWorkspace> get copyWith => __$OpenWorkspaceCopyWithImpl<_OpenWorkspace>(this, _$identity);


@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  properties
    ..add(DiagnosticsProperty('type', 'OpenWorkspace'))
    ..add(DiagnosticsProperty('name', name))..add(DiagnosticsProperty('space', space))..add(DiagnosticsProperty('rooms', rooms))..add(DiagnosticsProperty('talk', talk))..add(DiagnosticsProperty('bots', bots))..add(DiagnosticsProperty('spaceBots', spaceBots))..add(DiagnosticsProperty('connections', connections))..add(DiagnosticsProperty('filesChanged', filesChanged));
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _OpenWorkspace&&(identical(other.name, name) || other.name == name)&&(identical(other.space, space) || other.space == space)&&const DeepCollectionEquality().equals(other._rooms, _rooms)&&(identical(other.talk, talk) || other.talk == talk)&&const DeepCollectionEquality().equals(other._bots, _bots)&&const DeepCollectionEquality().equals(other._spaceBots, _spaceBots)&&const DeepCollectionEquality().equals(other._connections, _connections)&&(identical(other.filesChanged, filesChanged) || other.filesChanged == filesChanged));
}


@override
int get hashCode => Object.hash(runtimeType,name,space,const DeepCollectionEquality().hash(_rooms),talk,const DeepCollectionEquality().hash(_bots),const DeepCollectionEquality().hash(_spaceBots),const DeepCollectionEquality().hash(_connections),filesChanged);

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  return 'OpenWorkspace(name: $name, space: $space, rooms: $rooms, talk: $talk, bots: $bots, spaceBots: $spaceBots, connections: $connections, filesChanged: $filesChanged)';
}


}

/// @nodoc
abstract mixin class _$OpenWorkspaceCopyWith<$Res> implements $OpenWorkspaceCopyWith<$Res> {
  factory _$OpenWorkspaceCopyWith(_OpenWorkspace value, $Res Function(_OpenWorkspace) _then) = __$OpenWorkspaceCopyWithImpl;
@override @useResult
$Res call({
 String name, Workspace? space, List<WorkspaceRoom> rooms, ConversationAt? talk, List<Bot> bots, List<Bot> spaceBots, Map<String, ({String auth, bool connected, String name})> connections, int filesChanged
});




}
/// @nodoc
class __$OpenWorkspaceCopyWithImpl<$Res>
    implements _$OpenWorkspaceCopyWith<$Res> {
  __$OpenWorkspaceCopyWithImpl(this._self, this._then);

  final _OpenWorkspace _self;
  final $Res Function(_OpenWorkspace) _then;

/// Create a copy of OpenWorkspace
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? name = null,Object? space = freezed,Object? rooms = null,Object? talk = freezed,Object? bots = null,Object? spaceBots = null,Object? connections = null,Object? filesChanged = null,}) {
  return _then(_OpenWorkspace(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,space: freezed == space ? _self.space : space // ignore: cast_nullable_to_non_nullable
as Workspace?,rooms: null == rooms ? _self._rooms : rooms // ignore: cast_nullable_to_non_nullable
as List<WorkspaceRoom>,talk: freezed == talk ? _self.talk : talk // ignore: cast_nullable_to_non_nullable
as ConversationAt?,bots: null == bots ? _self._bots : bots // ignore: cast_nullable_to_non_nullable
as List<Bot>,spaceBots: null == spaceBots ? _self._spaceBots : spaceBots // ignore: cast_nullable_to_non_nullable
as List<Bot>,connections: null == connections ? _self._connections : connections // ignore: cast_nullable_to_non_nullable
as Map<String, ({String auth, bool connected, String name})>,filesChanged: null == filesChanged ? _self.filesChanged : filesChanged // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

// dart format on
