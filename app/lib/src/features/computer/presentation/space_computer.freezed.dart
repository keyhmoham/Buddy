// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'space_computer.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$SpaceComputer implements DiagnosticableTreeMixin {

/// As the node last described it.
 ComputerInfo get last; bool get loaded;/// The node could not be reached the last time.
 Object? get error;/// What this screen asked for and waits on, shown at once.
 ComputerState? get asked;
/// Create a copy of SpaceComputer
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SpaceComputerCopyWith<SpaceComputer> get copyWith => _$SpaceComputerCopyWithImpl<SpaceComputer>(this as SpaceComputer, _$identity);


@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  properties
    ..add(DiagnosticsProperty('type', 'SpaceComputer'))
    ..add(DiagnosticsProperty('last', last))..add(DiagnosticsProperty('loaded', loaded))..add(DiagnosticsProperty('error', error))..add(DiagnosticsProperty('asked', asked));
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SpaceComputer&&(identical(other.last, last) || other.last == last)&&(identical(other.loaded, loaded) || other.loaded == loaded)&&const DeepCollectionEquality().equals(other.error, error)&&(identical(other.asked, asked) || other.asked == asked));
}


@override
int get hashCode => Object.hash(runtimeType,last,loaded,const DeepCollectionEquality().hash(error),asked);

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  return 'SpaceComputer(last: $last, loaded: $loaded, error: $error, asked: $asked)';
}


}

/// @nodoc
abstract mixin class $SpaceComputerCopyWith<$Res>  {
  factory $SpaceComputerCopyWith(SpaceComputer value, $Res Function(SpaceComputer) _then) = _$SpaceComputerCopyWithImpl;
@useResult
$Res call({
 ComputerInfo last, bool loaded, Object? error, ComputerState? asked
});




}
/// @nodoc
class _$SpaceComputerCopyWithImpl<$Res>
    implements $SpaceComputerCopyWith<$Res> {
  _$SpaceComputerCopyWithImpl(this._self, this._then);

  final SpaceComputer _self;
  final $Res Function(SpaceComputer) _then;

/// Create a copy of SpaceComputer
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? last = null,Object? loaded = null,Object? error = freezed,Object? asked = freezed,}) {
  return _then(_self.copyWith(
last: null == last ? _self.last : last // ignore: cast_nullable_to_non_nullable
as ComputerInfo,loaded: null == loaded ? _self.loaded : loaded // ignore: cast_nullable_to_non_nullable
as bool,error: freezed == error ? _self.error : error ,asked: freezed == asked ? _self.asked : asked // ignore: cast_nullable_to_non_nullable
as ComputerState?,
  ));
}

}


/// Adds pattern-matching-related methods to [SpaceComputer].
extension SpaceComputerPatterns on SpaceComputer {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _SpaceComputer value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _SpaceComputer() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _SpaceComputer value)  $default,){
final _that = this;
switch (_that) {
case _SpaceComputer():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _SpaceComputer value)?  $default,){
final _that = this;
switch (_that) {
case _SpaceComputer() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( ComputerInfo last,  bool loaded,  Object? error,  ComputerState? asked)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _SpaceComputer() when $default != null:
return $default(_that.last,_that.loaded,_that.error,_that.asked);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( ComputerInfo last,  bool loaded,  Object? error,  ComputerState? asked)  $default,) {final _that = this;
switch (_that) {
case _SpaceComputer():
return $default(_that.last,_that.loaded,_that.error,_that.asked);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( ComputerInfo last,  bool loaded,  Object? error,  ComputerState? asked)?  $default,) {final _that = this;
switch (_that) {
case _SpaceComputer() when $default != null:
return $default(_that.last,_that.loaded,_that.error,_that.asked);case _:
  return null;

}
}

}

/// @nodoc


class _SpaceComputer extends SpaceComputer with DiagnosticableTreeMixin {
  const _SpaceComputer({this.last = const ComputerInfo(), this.loaded = false, this.error, this.asked}): super._();
  

/// As the node last described it.
@override@JsonKey() final  ComputerInfo last;
@override@JsonKey() final  bool loaded;
/// The node could not be reached the last time.
@override final  Object? error;
/// What this screen asked for and waits on, shown at once.
@override final  ComputerState? asked;

/// Create a copy of SpaceComputer
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$SpaceComputerCopyWith<_SpaceComputer> get copyWith => __$SpaceComputerCopyWithImpl<_SpaceComputer>(this, _$identity);


@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  properties
    ..add(DiagnosticsProperty('type', 'SpaceComputer'))
    ..add(DiagnosticsProperty('last', last))..add(DiagnosticsProperty('loaded', loaded))..add(DiagnosticsProperty('error', error))..add(DiagnosticsProperty('asked', asked));
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _SpaceComputer&&(identical(other.last, last) || other.last == last)&&(identical(other.loaded, loaded) || other.loaded == loaded)&&const DeepCollectionEquality().equals(other.error, error)&&(identical(other.asked, asked) || other.asked == asked));
}


@override
int get hashCode => Object.hash(runtimeType,last,loaded,const DeepCollectionEquality().hash(error),asked);

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  return 'SpaceComputer(last: $last, loaded: $loaded, error: $error, asked: $asked)';
}


}

/// @nodoc
abstract mixin class _$SpaceComputerCopyWith<$Res> implements $SpaceComputerCopyWith<$Res> {
  factory _$SpaceComputerCopyWith(_SpaceComputer value, $Res Function(_SpaceComputer) _then) = __$SpaceComputerCopyWithImpl;
@override @useResult
$Res call({
 ComputerInfo last, bool loaded, Object? error, ComputerState? asked
});




}
/// @nodoc
class __$SpaceComputerCopyWithImpl<$Res>
    implements _$SpaceComputerCopyWith<$Res> {
  __$SpaceComputerCopyWithImpl(this._self, this._then);

  final _SpaceComputer _self;
  final $Res Function(_SpaceComputer) _then;

/// Create a copy of SpaceComputer
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? last = null,Object? loaded = null,Object? error = freezed,Object? asked = freezed,}) {
  return _then(_SpaceComputer(
last: null == last ? _self.last : last // ignore: cast_nullable_to_non_nullable
as ComputerInfo,loaded: null == loaded ? _self.loaded : loaded // ignore: cast_nullable_to_non_nullable
as bool,error: freezed == error ? _self.error : error ,asked: freezed == asked ? _self.asked : asked // ignore: cast_nullable_to_non_nullable
as ComputerState?,
  ));
}


}

// dart format on
