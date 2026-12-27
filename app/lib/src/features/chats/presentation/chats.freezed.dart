// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'chats.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$Chats implements DiagnosticableTreeMixin {

 List<ChatSummary> get all; List<ChatSummary> get direct; List<ChatSummary> get projects;/// The person's agents by bot id and by account id, so a row shows the
/// same face as the open chat.
 Map<String, Bot> get agents;/// The accounts and the spaces whose notifications are off.
 Set<String> get mutedPeers; Set<String> get mutedSpaces;/// Nothing is known yet, not even from the last visit.
 bool get loading;/// Why nothing could be read; null while there is something to show.
 String? get error;
/// Create a copy of Chats
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ChatsCopyWith<Chats> get copyWith => _$ChatsCopyWithImpl<Chats>(this as Chats, _$identity);


@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  properties
    ..add(DiagnosticsProperty('type', 'Chats'))
    ..add(DiagnosticsProperty('all', all))..add(DiagnosticsProperty('direct', direct))..add(DiagnosticsProperty('projects', projects))..add(DiagnosticsProperty('agents', agents))..add(DiagnosticsProperty('mutedPeers', mutedPeers))..add(DiagnosticsProperty('mutedSpaces', mutedSpaces))..add(DiagnosticsProperty('loading', loading))..add(DiagnosticsProperty('error', error));
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Chats&&const DeepCollectionEquality().equals(other.all, all)&&const DeepCollectionEquality().equals(other.direct, direct)&&const DeepCollectionEquality().equals(other.projects, projects)&&const DeepCollectionEquality().equals(other.agents, agents)&&const DeepCollectionEquality().equals(other.mutedPeers, mutedPeers)&&const DeepCollectionEquality().equals(other.mutedSpaces, mutedSpaces)&&(identical(other.loading, loading) || other.loading == loading)&&(identical(other.error, error) || other.error == error));
}


@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(all),const DeepCollectionEquality().hash(direct),const DeepCollectionEquality().hash(projects),const DeepCollectionEquality().hash(agents),const DeepCollectionEquality().hash(mutedPeers),const DeepCollectionEquality().hash(mutedSpaces),loading,error);

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  return 'Chats(all: $all, direct: $direct, projects: $projects, agents: $agents, mutedPeers: $mutedPeers, mutedSpaces: $mutedSpaces, loading: $loading, error: $error)';
}


}

/// @nodoc
abstract mixin class $ChatsCopyWith<$Res>  {
  factory $ChatsCopyWith(Chats value, $Res Function(Chats) _then) = _$ChatsCopyWithImpl;
@useResult
$Res call({
 List<ChatSummary> direct, List<ChatSummary> projects, Map<String, Bot> agents, Set<String> mutedPeers, Set<String> mutedSpaces, bool loading, String? error
});




}
/// @nodoc
class _$ChatsCopyWithImpl<$Res>
    implements $ChatsCopyWith<$Res> {
  _$ChatsCopyWithImpl(this._self, this._then);

  final Chats _self;
  final $Res Function(Chats) _then;

/// Create a copy of Chats
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? direct = null,Object? projects = null,Object? agents = null,Object? mutedPeers = null,Object? mutedSpaces = null,Object? loading = null,Object? error = freezed,}) {
  return _then(_self.copyWith(
direct: null == direct ? _self.direct : direct // ignore: cast_nullable_to_non_nullable
as List<ChatSummary>,projects: null == projects ? _self.projects : projects // ignore: cast_nullable_to_non_nullable
as List<ChatSummary>,agents: null == agents ? _self.agents : agents // ignore: cast_nullable_to_non_nullable
as Map<String, Bot>,mutedPeers: null == mutedPeers ? _self.mutedPeers : mutedPeers // ignore: cast_nullable_to_non_nullable
as Set<String>,mutedSpaces: null == mutedSpaces ? _self.mutedSpaces : mutedSpaces // ignore: cast_nullable_to_non_nullable
as Set<String>,loading: null == loading ? _self.loading : loading // ignore: cast_nullable_to_non_nullable
as bool,error: freezed == error ? _self.error : error // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [Chats].
extension ChatsPatterns on Chats {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Chats value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Chats() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Chats value)  $default,){
final _that = this;
switch (_that) {
case _Chats():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Chats value)?  $default,){
final _that = this;
switch (_that) {
case _Chats() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( List<ChatSummary> direct,  List<ChatSummary> projects,  Map<String, Bot> agents,  Set<String> mutedPeers,  Set<String> mutedSpaces,  bool loading,  String? error)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Chats() when $default != null:
return $default(_that.direct,_that.projects,_that.agents,_that.mutedPeers,_that.mutedSpaces,_that.loading,_that.error);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( List<ChatSummary> direct,  List<ChatSummary> projects,  Map<String, Bot> agents,  Set<String> mutedPeers,  Set<String> mutedSpaces,  bool loading,  String? error)  $default,) {final _that = this;
switch (_that) {
case _Chats():
return $default(_that.direct,_that.projects,_that.agents,_that.mutedPeers,_that.mutedSpaces,_that.loading,_that.error);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( List<ChatSummary> direct,  List<ChatSummary> projects,  Map<String, Bot> agents,  Set<String> mutedPeers,  Set<String> mutedSpaces,  bool loading,  String? error)?  $default,) {final _that = this;
switch (_that) {
case _Chats() when $default != null:
return $default(_that.direct,_that.projects,_that.agents,_that.mutedPeers,_that.mutedSpaces,_that.loading,_that.error);case _:
  return null;

}
}

}

/// @nodoc


class _Chats extends Chats with DiagnosticableTreeMixin {
   _Chats({final  List<ChatSummary> direct = const [], final  List<ChatSummary> projects = const [], final  Map<String, Bot> agents = const {}, final  Set<String> mutedPeers = const {}, final  Set<String> mutedSpaces = const {}, this.loading = true, this.error}): _direct = direct,_projects = projects,_agents = agents,_mutedPeers = mutedPeers,_mutedSpaces = mutedSpaces,super._();
  

 final  List<ChatSummary> _direct;
@override@JsonKey() List<ChatSummary> get direct {
  if (_direct is EqualUnmodifiableListView) return _direct;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_direct);
}

 final  List<ChatSummary> _projects;
@override@JsonKey() List<ChatSummary> get projects {
  if (_projects is EqualUnmodifiableListView) return _projects;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_projects);
}

/// The person's agents by bot id and by account id, so a row shows the
/// same face as the open chat.
 final  Map<String, Bot> _agents;
/// The person's agents by bot id and by account id, so a row shows the
/// same face as the open chat.
@override@JsonKey() Map<String, Bot> get agents {
  if (_agents is EqualUnmodifiableMapView) return _agents;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_agents);
}

/// The accounts and the spaces whose notifications are off.
 final  Set<String> _mutedPeers;
/// The accounts and the spaces whose notifications are off.
@override@JsonKey() Set<String> get mutedPeers {
  if (_mutedPeers is EqualUnmodifiableSetView) return _mutedPeers;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableSetView(_mutedPeers);
}

 final  Set<String> _mutedSpaces;
@override@JsonKey() Set<String> get mutedSpaces {
  if (_mutedSpaces is EqualUnmodifiableSetView) return _mutedSpaces;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableSetView(_mutedSpaces);
}

/// Nothing is known yet, not even from the last visit.
@override@JsonKey() final  bool loading;
/// Why nothing could be read; null while there is something to show.
@override final  String? error;

/// Create a copy of Chats
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ChatsCopyWith<_Chats> get copyWith => __$ChatsCopyWithImpl<_Chats>(this, _$identity);


@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  properties
    ..add(DiagnosticsProperty('type', 'Chats'))
    ..add(DiagnosticsProperty('direct', direct))..add(DiagnosticsProperty('projects', projects))..add(DiagnosticsProperty('agents', agents))..add(DiagnosticsProperty('mutedPeers', mutedPeers))..add(DiagnosticsProperty('mutedSpaces', mutedSpaces))..add(DiagnosticsProperty('loading', loading))..add(DiagnosticsProperty('error', error));
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _Chats&&const DeepCollectionEquality().equals(other._direct, _direct)&&const DeepCollectionEquality().equals(other._projects, _projects)&&const DeepCollectionEquality().equals(other._agents, _agents)&&const DeepCollectionEquality().equals(other._mutedPeers, _mutedPeers)&&const DeepCollectionEquality().equals(other._mutedSpaces, _mutedSpaces)&&(identical(other.loading, loading) || other.loading == loading)&&(identical(other.error, error) || other.error == error));
}


@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(_direct),const DeepCollectionEquality().hash(_projects),const DeepCollectionEquality().hash(_agents),const DeepCollectionEquality().hash(_mutedPeers),const DeepCollectionEquality().hash(_mutedSpaces),loading,error);

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  return 'Chats(direct: $direct, projects: $projects, agents: $agents, mutedPeers: $mutedPeers, mutedSpaces: $mutedSpaces, loading: $loading, error: $error)';
}


}

/// @nodoc
abstract mixin class _$ChatsCopyWith<$Res> implements $ChatsCopyWith<$Res> {
  factory _$ChatsCopyWith(_Chats value, $Res Function(_Chats) _then) = __$ChatsCopyWithImpl;
@override @useResult
$Res call({
 List<ChatSummary> direct, List<ChatSummary> projects, Map<String, Bot> agents, Set<String> mutedPeers, Set<String> mutedSpaces, bool loading, String? error
});




}
/// @nodoc
class __$ChatsCopyWithImpl<$Res>
    implements _$ChatsCopyWith<$Res> {
  __$ChatsCopyWithImpl(this._self, this._then);

  final _Chats _self;
  final $Res Function(_Chats) _then;

/// Create a copy of Chats
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? direct = null,Object? projects = null,Object? agents = null,Object? mutedPeers = null,Object? mutedSpaces = null,Object? loading = null,Object? error = freezed,}) {
  return _then(_Chats(
direct: null == direct ? _self._direct : direct // ignore: cast_nullable_to_non_nullable
as List<ChatSummary>,projects: null == projects ? _self._projects : projects // ignore: cast_nullable_to_non_nullable
as List<ChatSummary>,agents: null == agents ? _self._agents : agents // ignore: cast_nullable_to_non_nullable
as Map<String, Bot>,mutedPeers: null == mutedPeers ? _self._mutedPeers : mutedPeers // ignore: cast_nullable_to_non_nullable
as Set<String>,mutedSpaces: null == mutedSpaces ? _self._mutedSpaces : mutedSpaces // ignore: cast_nullable_to_non_nullable
as Set<String>,loading: null == loading ? _self.loading : loading // ignore: cast_nullable_to_non_nullable
as bool,error: freezed == error ? _self.error : error // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

// dart format on
