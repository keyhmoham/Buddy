// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'notify_prefs.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$NotifyPrefs {

 Set<String> get off; Set<String> get mutedPeers; Set<String> get mutedSpaces;
/// Create a copy of NotifyPrefs
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$NotifyPrefsCopyWith<NotifyPrefs> get copyWith => _$NotifyPrefsCopyWithImpl<NotifyPrefs>(this as NotifyPrefs, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is NotifyPrefs&&const DeepCollectionEquality().equals(other.off, off)&&const DeepCollectionEquality().equals(other.mutedPeers, mutedPeers)&&const DeepCollectionEquality().equals(other.mutedSpaces, mutedSpaces));
}


@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(off),const DeepCollectionEquality().hash(mutedPeers),const DeepCollectionEquality().hash(mutedSpaces));

@override
String toString() {
  return 'NotifyPrefs(off: $off, mutedPeers: $mutedPeers, mutedSpaces: $mutedSpaces)';
}


}

/// @nodoc
abstract mixin class $NotifyPrefsCopyWith<$Res>  {
  factory $NotifyPrefsCopyWith(NotifyPrefs value, $Res Function(NotifyPrefs) _then) = _$NotifyPrefsCopyWithImpl;
@useResult
$Res call({
 Set<String> off, Set<String> mutedPeers, Set<String> mutedSpaces
});




}
/// @nodoc
class _$NotifyPrefsCopyWithImpl<$Res>
    implements $NotifyPrefsCopyWith<$Res> {
  _$NotifyPrefsCopyWithImpl(this._self, this._then);

  final NotifyPrefs _self;
  final $Res Function(NotifyPrefs) _then;

/// Create a copy of NotifyPrefs
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? off = null,Object? mutedPeers = null,Object? mutedSpaces = null,}) {
  return _then(_self.copyWith(
off: null == off ? _self.off : off // ignore: cast_nullable_to_non_nullable
as Set<String>,mutedPeers: null == mutedPeers ? _self.mutedPeers : mutedPeers // ignore: cast_nullable_to_non_nullable
as Set<String>,mutedSpaces: null == mutedSpaces ? _self.mutedSpaces : mutedSpaces // ignore: cast_nullable_to_non_nullable
as Set<String>,
  ));
}

}


/// Adds pattern-matching-related methods to [NotifyPrefs].
extension NotifyPrefsPatterns on NotifyPrefs {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _NotifyPrefs value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _NotifyPrefs() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _NotifyPrefs value)  $default,){
final _that = this;
switch (_that) {
case _NotifyPrefs():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _NotifyPrefs value)?  $default,){
final _that = this;
switch (_that) {
case _NotifyPrefs() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( Set<String> off,  Set<String> mutedPeers,  Set<String> mutedSpaces)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _NotifyPrefs() when $default != null:
return $default(_that.off,_that.mutedPeers,_that.mutedSpaces);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( Set<String> off,  Set<String> mutedPeers,  Set<String> mutedSpaces)  $default,) {final _that = this;
switch (_that) {
case _NotifyPrefs():
return $default(_that.off,_that.mutedPeers,_that.mutedSpaces);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( Set<String> off,  Set<String> mutedPeers,  Set<String> mutedSpaces)?  $default,) {final _that = this;
switch (_that) {
case _NotifyPrefs() when $default != null:
return $default(_that.off,_that.mutedPeers,_that.mutedSpaces);case _:
  return null;

}
}

}

/// @nodoc


class _NotifyPrefs extends NotifyPrefs {
  const _NotifyPrefs({final  Set<String> off = const {}, final  Set<String> mutedPeers = const {}, final  Set<String> mutedSpaces = const {}}): _off = off,_mutedPeers = mutedPeers,_mutedSpaces = mutedSpaces,super._();
  

 final  Set<String> _off;
@override@JsonKey() Set<String> get off {
  if (_off is EqualUnmodifiableSetView) return _off;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableSetView(_off);
}

 final  Set<String> _mutedPeers;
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


/// Create a copy of NotifyPrefs
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$NotifyPrefsCopyWith<_NotifyPrefs> get copyWith => __$NotifyPrefsCopyWithImpl<_NotifyPrefs>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _NotifyPrefs&&const DeepCollectionEquality().equals(other._off, _off)&&const DeepCollectionEquality().equals(other._mutedPeers, _mutedPeers)&&const DeepCollectionEquality().equals(other._mutedSpaces, _mutedSpaces));
}


@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(_off),const DeepCollectionEquality().hash(_mutedPeers),const DeepCollectionEquality().hash(_mutedSpaces));

@override
String toString() {
  return 'NotifyPrefs(off: $off, mutedPeers: $mutedPeers, mutedSpaces: $mutedSpaces)';
}


}

/// @nodoc
abstract mixin class _$NotifyPrefsCopyWith<$Res> implements $NotifyPrefsCopyWith<$Res> {
  factory _$NotifyPrefsCopyWith(_NotifyPrefs value, $Res Function(_NotifyPrefs) _then) = __$NotifyPrefsCopyWithImpl;
@override @useResult
$Res call({
 Set<String> off, Set<String> mutedPeers, Set<String> mutedSpaces
});




}
/// @nodoc
class __$NotifyPrefsCopyWithImpl<$Res>
    implements _$NotifyPrefsCopyWith<$Res> {
  __$NotifyPrefsCopyWithImpl(this._self, this._then);

  final _NotifyPrefs _self;
  final $Res Function(_NotifyPrefs) _then;

/// Create a copy of NotifyPrefs
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? off = null,Object? mutedPeers = null,Object? mutedSpaces = null,}) {
  return _then(_NotifyPrefs(
off: null == off ? _self._off : off // ignore: cast_nullable_to_non_nullable
as Set<String>,mutedPeers: null == mutedPeers ? _self._mutedPeers : mutedPeers // ignore: cast_nullable_to_non_nullable
as Set<String>,mutedSpaces: null == mutedSpaces ? _self._mutedSpaces : mutedSpaces // ignore: cast_nullable_to_non_nullable
as Set<String>,
  ));
}


}

// dart format on
