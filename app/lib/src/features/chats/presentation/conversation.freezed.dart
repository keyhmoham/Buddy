// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'conversation.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$Conversation implements DiagnosticableTreeMixin {

 ChatSummary get chat;/// The open thread of the chat's room; null for its main thread.
 RoomThread? get thread; RoomChatPage get page; List<Bot> get agents; List<Bot> get apps; List<Bot> get allBots; Map<String, ({String auth, bool connected, String name})> get connections;/// Until the first read of this chat ends, well or not.
 bool get waiting; bool get loadingOlder;
/// Create a copy of Conversation
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ConversationCopyWith<Conversation> get copyWith => _$ConversationCopyWithImpl<Conversation>(this as Conversation, _$identity);


@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  properties
    ..add(DiagnosticsProperty('type', 'Conversation'))
    ..add(DiagnosticsProperty('chat', chat))..add(DiagnosticsProperty('thread', thread))..add(DiagnosticsProperty('page', page))..add(DiagnosticsProperty('agents', agents))..add(DiagnosticsProperty('apps', apps))..add(DiagnosticsProperty('allBots', allBots))..add(DiagnosticsProperty('connections', connections))..add(DiagnosticsProperty('waiting', waiting))..add(DiagnosticsProperty('loadingOlder', loadingOlder));
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Conversation&&(identical(other.chat, chat) || other.chat == chat)&&(identical(other.thread, thread) || other.thread == thread)&&(identical(other.page, page) || other.page == page)&&const DeepCollectionEquality().equals(other.agents, agents)&&const DeepCollectionEquality().equals(other.apps, apps)&&const DeepCollectionEquality().equals(other.allBots, allBots)&&const DeepCollectionEquality().equals(other.connections, connections)&&(identical(other.waiting, waiting) || other.waiting == waiting)&&(identical(other.loadingOlder, loadingOlder) || other.loadingOlder == loadingOlder));
}


@override
int get hashCode => Object.hash(runtimeType,chat,thread,page,const DeepCollectionEquality().hash(agents),const DeepCollectionEquality().hash(apps),const DeepCollectionEquality().hash(allBots),const DeepCollectionEquality().hash(connections),waiting,loadingOlder);

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  return 'Conversation(chat: $chat, thread: $thread, page: $page, agents: $agents, apps: $apps, allBots: $allBots, connections: $connections, waiting: $waiting, loadingOlder: $loadingOlder)';
}


}

/// @nodoc
abstract mixin class $ConversationCopyWith<$Res>  {
  factory $ConversationCopyWith(Conversation value, $Res Function(Conversation) _then) = _$ConversationCopyWithImpl;
@useResult
$Res call({
 ChatSummary chat, RoomThread? thread, RoomChatPage page, List<Bot> agents, List<Bot> apps, List<Bot> allBots, Map<String, ({String auth, bool connected, String name})> connections, bool waiting, bool loadingOlder
});




}
/// @nodoc
class _$ConversationCopyWithImpl<$Res>
    implements $ConversationCopyWith<$Res> {
  _$ConversationCopyWithImpl(this._self, this._then);

  final Conversation _self;
  final $Res Function(Conversation) _then;

/// Create a copy of Conversation
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? chat = null,Object? thread = freezed,Object? page = null,Object? agents = null,Object? apps = null,Object? allBots = null,Object? connections = null,Object? waiting = null,Object? loadingOlder = null,}) {
  return _then(_self.copyWith(
chat: null == chat ? _self.chat : chat // ignore: cast_nullable_to_non_nullable
as ChatSummary,thread: freezed == thread ? _self.thread : thread // ignore: cast_nullable_to_non_nullable
as RoomThread?,page: null == page ? _self.page : page // ignore: cast_nullable_to_non_nullable
as RoomChatPage,agents: null == agents ? _self.agents : agents // ignore: cast_nullable_to_non_nullable
as List<Bot>,apps: null == apps ? _self.apps : apps // ignore: cast_nullable_to_non_nullable
as List<Bot>,allBots: null == allBots ? _self.allBots : allBots // ignore: cast_nullable_to_non_nullable
as List<Bot>,connections: null == connections ? _self.connections : connections // ignore: cast_nullable_to_non_nullable
as Map<String, ({String auth, bool connected, String name})>,waiting: null == waiting ? _self.waiting : waiting // ignore: cast_nullable_to_non_nullable
as bool,loadingOlder: null == loadingOlder ? _self.loadingOlder : loadingOlder // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [Conversation].
extension ConversationPatterns on Conversation {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Conversation value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Conversation() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Conversation value)  $default,){
final _that = this;
switch (_that) {
case _Conversation():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Conversation value)?  $default,){
final _that = this;
switch (_that) {
case _Conversation() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( ChatSummary chat,  RoomThread? thread,  RoomChatPage page,  List<Bot> agents,  List<Bot> apps,  List<Bot> allBots,  Map<String, ({String auth, bool connected, String name})> connections,  bool waiting,  bool loadingOlder)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Conversation() when $default != null:
return $default(_that.chat,_that.thread,_that.page,_that.agents,_that.apps,_that.allBots,_that.connections,_that.waiting,_that.loadingOlder);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( ChatSummary chat,  RoomThread? thread,  RoomChatPage page,  List<Bot> agents,  List<Bot> apps,  List<Bot> allBots,  Map<String, ({String auth, bool connected, String name})> connections,  bool waiting,  bool loadingOlder)  $default,) {final _that = this;
switch (_that) {
case _Conversation():
return $default(_that.chat,_that.thread,_that.page,_that.agents,_that.apps,_that.allBots,_that.connections,_that.waiting,_that.loadingOlder);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( ChatSummary chat,  RoomThread? thread,  RoomChatPage page,  List<Bot> agents,  List<Bot> apps,  List<Bot> allBots,  Map<String, ({String auth, bool connected, String name})> connections,  bool waiting,  bool loadingOlder)?  $default,) {final _that = this;
switch (_that) {
case _Conversation() when $default != null:
return $default(_that.chat,_that.thread,_that.page,_that.agents,_that.apps,_that.allBots,_that.connections,_that.waiting,_that.loadingOlder);case _:
  return null;

}
}

}

/// @nodoc


class _Conversation extends Conversation with DiagnosticableTreeMixin {
  const _Conversation({required this.chat, this.thread, this.page = const RoomChatPage(), final  List<Bot> agents = const [], final  List<Bot> apps = const [], final  List<Bot> allBots = const [], final  Map<String, ({String auth, bool connected, String name})> connections = const {}, this.waiting = true, this.loadingOlder = false}): _agents = agents,_apps = apps,_allBots = allBots,_connections = connections,super._();
  

@override final  ChatSummary chat;
/// The open thread of the chat's room; null for its main thread.
@override final  RoomThread? thread;
@override@JsonKey() final  RoomChatPage page;
 final  List<Bot> _agents;
@override@JsonKey() List<Bot> get agents {
  if (_agents is EqualUnmodifiableListView) return _agents;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_agents);
}

 final  List<Bot> _apps;
@override@JsonKey() List<Bot> get apps {
  if (_apps is EqualUnmodifiableListView) return _apps;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_apps);
}

 final  List<Bot> _allBots;
@override@JsonKey() List<Bot> get allBots {
  if (_allBots is EqualUnmodifiableListView) return _allBots;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_allBots);
}

 final  Map<String, ({String auth, bool connected, String name})> _connections;
@override@JsonKey() Map<String, ({String auth, bool connected, String name})> get connections {
  if (_connections is EqualUnmodifiableMapView) return _connections;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_connections);
}

/// Until the first read of this chat ends, well or not.
@override@JsonKey() final  bool waiting;
@override@JsonKey() final  bool loadingOlder;

/// Create a copy of Conversation
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ConversationCopyWith<_Conversation> get copyWith => __$ConversationCopyWithImpl<_Conversation>(this, _$identity);


@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  properties
    ..add(DiagnosticsProperty('type', 'Conversation'))
    ..add(DiagnosticsProperty('chat', chat))..add(DiagnosticsProperty('thread', thread))..add(DiagnosticsProperty('page', page))..add(DiagnosticsProperty('agents', agents))..add(DiagnosticsProperty('apps', apps))..add(DiagnosticsProperty('allBots', allBots))..add(DiagnosticsProperty('connections', connections))..add(DiagnosticsProperty('waiting', waiting))..add(DiagnosticsProperty('loadingOlder', loadingOlder));
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _Conversation&&(identical(other.chat, chat) || other.chat == chat)&&(identical(other.thread, thread) || other.thread == thread)&&(identical(other.page, page) || other.page == page)&&const DeepCollectionEquality().equals(other._agents, _agents)&&const DeepCollectionEquality().equals(other._apps, _apps)&&const DeepCollectionEquality().equals(other._allBots, _allBots)&&const DeepCollectionEquality().equals(other._connections, _connections)&&(identical(other.waiting, waiting) || other.waiting == waiting)&&(identical(other.loadingOlder, loadingOlder) || other.loadingOlder == loadingOlder));
}


@override
int get hashCode => Object.hash(runtimeType,chat,thread,page,const DeepCollectionEquality().hash(_agents),const DeepCollectionEquality().hash(_apps),const DeepCollectionEquality().hash(_allBots),const DeepCollectionEquality().hash(_connections),waiting,loadingOlder);

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  return 'Conversation(chat: $chat, thread: $thread, page: $page, agents: $agents, apps: $apps, allBots: $allBots, connections: $connections, waiting: $waiting, loadingOlder: $loadingOlder)';
}


}

/// @nodoc
abstract mixin class _$ConversationCopyWith<$Res> implements $ConversationCopyWith<$Res> {
  factory _$ConversationCopyWith(_Conversation value, $Res Function(_Conversation) _then) = __$ConversationCopyWithImpl;
@override @useResult
$Res call({
 ChatSummary chat, RoomThread? thread, RoomChatPage page, List<Bot> agents, List<Bot> apps, List<Bot> allBots, Map<String, ({String auth, bool connected, String name})> connections, bool waiting, bool loadingOlder
});




}
/// @nodoc
class __$ConversationCopyWithImpl<$Res>
    implements _$ConversationCopyWith<$Res> {
  __$ConversationCopyWithImpl(this._self, this._then);

  final _Conversation _self;
  final $Res Function(_Conversation) _then;

/// Create a copy of Conversation
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? chat = null,Object? thread = freezed,Object? page = null,Object? agents = null,Object? apps = null,Object? allBots = null,Object? connections = null,Object? waiting = null,Object? loadingOlder = null,}) {
  return _then(_Conversation(
chat: null == chat ? _self.chat : chat // ignore: cast_nullable_to_non_nullable
as ChatSummary,thread: freezed == thread ? _self.thread : thread // ignore: cast_nullable_to_non_nullable
as RoomThread?,page: null == page ? _self.page : page // ignore: cast_nullable_to_non_nullable
as RoomChatPage,agents: null == agents ? _self._agents : agents // ignore: cast_nullable_to_non_nullable
as List<Bot>,apps: null == apps ? _self._apps : apps // ignore: cast_nullable_to_non_nullable
as List<Bot>,allBots: null == allBots ? _self._allBots : allBots // ignore: cast_nullable_to_non_nullable
as List<Bot>,connections: null == connections ? _self._connections : connections // ignore: cast_nullable_to_non_nullable
as Map<String, ({String auth, bool connected, String name})>,waiting: null == waiting ? _self.waiting : waiting // ignore: cast_nullable_to_non_nullable
as bool,loadingOlder: null == loadingOlder ? _self.loadingOlder : loadingOlder // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

// dart format on
