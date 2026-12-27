// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'today.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$Today {

 Map<String, dynamic> get brief; List<Map<String, dynamic>> get tasks;/// False on a node without proactive work: nothing to show.
 bool get available; bool get loaded;/// The part the person opened.
 TodayFilter? get picked;
/// Create a copy of Today
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$TodayCopyWith<Today> get copyWith => _$TodayCopyWithImpl<Today>(this as Today, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Today&&const DeepCollectionEquality().equals(other.brief, brief)&&const DeepCollectionEquality().equals(other.tasks, tasks)&&(identical(other.available, available) || other.available == available)&&(identical(other.loaded, loaded) || other.loaded == loaded)&&(identical(other.picked, picked) || other.picked == picked));
}


@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(brief),const DeepCollectionEquality().hash(tasks),available,loaded,picked);

@override
String toString() {
  return 'Today(brief: $brief, tasks: $tasks, available: $available, loaded: $loaded, picked: $picked)';
}


}

/// @nodoc
abstract mixin class $TodayCopyWith<$Res>  {
  factory $TodayCopyWith(Today value, $Res Function(Today) _then) = _$TodayCopyWithImpl;
@useResult
$Res call({
 Map<String, dynamic> brief, List<Map<String, dynamic>> tasks, bool available, bool loaded, TodayFilter? picked
});




}
/// @nodoc
class _$TodayCopyWithImpl<$Res>
    implements $TodayCopyWith<$Res> {
  _$TodayCopyWithImpl(this._self, this._then);

  final Today _self;
  final $Res Function(Today) _then;

/// Create a copy of Today
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? brief = null,Object? tasks = null,Object? available = null,Object? loaded = null,Object? picked = freezed,}) {
  return _then(_self.copyWith(
brief: null == brief ? _self.brief : brief // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>,tasks: null == tasks ? _self.tasks : tasks // ignore: cast_nullable_to_non_nullable
as List<Map<String, dynamic>>,available: null == available ? _self.available : available // ignore: cast_nullable_to_non_nullable
as bool,loaded: null == loaded ? _self.loaded : loaded // ignore: cast_nullable_to_non_nullable
as bool,picked: freezed == picked ? _self.picked : picked // ignore: cast_nullable_to_non_nullable
as TodayFilter?,
  ));
}

}


/// Adds pattern-matching-related methods to [Today].
extension TodayPatterns on Today {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Today value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Today() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Today value)  $default,){
final _that = this;
switch (_that) {
case _Today():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Today value)?  $default,){
final _that = this;
switch (_that) {
case _Today() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( Map<String, dynamic> brief,  List<Map<String, dynamic>> tasks,  bool available,  bool loaded,  TodayFilter? picked)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Today() when $default != null:
return $default(_that.brief,_that.tasks,_that.available,_that.loaded,_that.picked);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( Map<String, dynamic> brief,  List<Map<String, dynamic>> tasks,  bool available,  bool loaded,  TodayFilter? picked)  $default,) {final _that = this;
switch (_that) {
case _Today():
return $default(_that.brief,_that.tasks,_that.available,_that.loaded,_that.picked);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( Map<String, dynamic> brief,  List<Map<String, dynamic>> tasks,  bool available,  bool loaded,  TodayFilter? picked)?  $default,) {final _that = this;
switch (_that) {
case _Today() when $default != null:
return $default(_that.brief,_that.tasks,_that.available,_that.loaded,_that.picked);case _:
  return null;

}
}

}

/// @nodoc


class _Today extends Today {
  const _Today({final  Map<String, dynamic> brief = const {}, final  List<Map<String, dynamic>> tasks = const [], this.available = false, this.loaded = false, this.picked}): _brief = brief,_tasks = tasks,super._();
  

 final  Map<String, dynamic> _brief;
@override@JsonKey() Map<String, dynamic> get brief {
  if (_brief is EqualUnmodifiableMapView) return _brief;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_brief);
}

 final  List<Map<String, dynamic>> _tasks;
@override@JsonKey() List<Map<String, dynamic>> get tasks {
  if (_tasks is EqualUnmodifiableListView) return _tasks;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_tasks);
}

/// False on a node without proactive work: nothing to show.
@override@JsonKey() final  bool available;
@override@JsonKey() final  bool loaded;
/// The part the person opened.
@override final  TodayFilter? picked;

/// Create a copy of Today
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$TodayCopyWith<_Today> get copyWith => __$TodayCopyWithImpl<_Today>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _Today&&const DeepCollectionEquality().equals(other._brief, _brief)&&const DeepCollectionEquality().equals(other._tasks, _tasks)&&(identical(other.available, available) || other.available == available)&&(identical(other.loaded, loaded) || other.loaded == loaded)&&(identical(other.picked, picked) || other.picked == picked));
}


@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(_brief),const DeepCollectionEquality().hash(_tasks),available,loaded,picked);

@override
String toString() {
  return 'Today(brief: $brief, tasks: $tasks, available: $available, loaded: $loaded, picked: $picked)';
}


}

/// @nodoc
abstract mixin class _$TodayCopyWith<$Res> implements $TodayCopyWith<$Res> {
  factory _$TodayCopyWith(_Today value, $Res Function(_Today) _then) = __$TodayCopyWithImpl;
@override @useResult
$Res call({
 Map<String, dynamic> brief, List<Map<String, dynamic>> tasks, bool available, bool loaded, TodayFilter? picked
});




}
/// @nodoc
class __$TodayCopyWithImpl<$Res>
    implements _$TodayCopyWith<$Res> {
  __$TodayCopyWithImpl(this._self, this._then);

  final _Today _self;
  final $Res Function(_Today) _then;

/// Create a copy of Today
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? brief = null,Object? tasks = null,Object? available = null,Object? loaded = null,Object? picked = freezed,}) {
  return _then(_Today(
brief: null == brief ? _self._brief : brief // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>,tasks: null == tasks ? _self._tasks : tasks // ignore: cast_nullable_to_non_nullable
as List<Map<String, dynamic>>,available: null == available ? _self.available : available // ignore: cast_nullable_to_non_nullable
as bool,loaded: null == loaded ? _self.loaded : loaded // ignore: cast_nullable_to_non_nullable
as bool,picked: freezed == picked ? _self.picked : picked // ignore: cast_nullable_to_non_nullable
as TodayFilter?,
  ));
}


}

// dart format on
