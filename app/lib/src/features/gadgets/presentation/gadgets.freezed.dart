// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'gadgets.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$GadgetLayout {

 GadgetMode get mode; Offset get offset; Size get size;
/// Create a copy of GadgetLayout
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$GadgetLayoutCopyWith<GadgetLayout> get copyWith => _$GadgetLayoutCopyWithImpl<GadgetLayout>(this as GadgetLayout, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is GadgetLayout&&(identical(other.mode, mode) || other.mode == mode)&&(identical(other.offset, offset) || other.offset == offset)&&(identical(other.size, size) || other.size == size));
}


@override
int get hashCode => Object.hash(runtimeType,mode,offset,size);

@override
String toString() {
  return 'GadgetLayout(mode: $mode, offset: $offset, size: $size)';
}


}

/// @nodoc
abstract mixin class $GadgetLayoutCopyWith<$Res>  {
  factory $GadgetLayoutCopyWith(GadgetLayout value, $Res Function(GadgetLayout) _then) = _$GadgetLayoutCopyWithImpl;
@useResult
$Res call({
 GadgetMode mode, Offset offset, Size size
});




}
/// @nodoc
class _$GadgetLayoutCopyWithImpl<$Res>
    implements $GadgetLayoutCopyWith<$Res> {
  _$GadgetLayoutCopyWithImpl(this._self, this._then);

  final GadgetLayout _self;
  final $Res Function(GadgetLayout) _then;

/// Create a copy of GadgetLayout
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? mode = null,Object? offset = null,Object? size = null,}) {
  return _then(_self.copyWith(
mode: null == mode ? _self.mode : mode // ignore: cast_nullable_to_non_nullable
as GadgetMode,offset: null == offset ? _self.offset : offset // ignore: cast_nullable_to_non_nullable
as Offset,size: null == size ? _self.size : size // ignore: cast_nullable_to_non_nullable
as Size,
  ));
}

}


/// Adds pattern-matching-related methods to [GadgetLayout].
extension GadgetLayoutPatterns on GadgetLayout {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _GadgetLayout value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _GadgetLayout() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _GadgetLayout value)  $default,){
final _that = this;
switch (_that) {
case _GadgetLayout():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _GadgetLayout value)?  $default,){
final _that = this;
switch (_that) {
case _GadgetLayout() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( GadgetMode mode,  Offset offset,  Size size)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _GadgetLayout() when $default != null:
return $default(_that.mode,_that.offset,_that.size);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( GadgetMode mode,  Offset offset,  Size size)  $default,) {final _that = this;
switch (_that) {
case _GadgetLayout():
return $default(_that.mode,_that.offset,_that.size);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( GadgetMode mode,  Offset offset,  Size size)?  $default,) {final _that = this;
switch (_that) {
case _GadgetLayout() when $default != null:
return $default(_that.mode,_that.offset,_that.size);case _:
  return null;

}
}

}

/// @nodoc


class _GadgetLayout implements GadgetLayout {
  const _GadgetLayout({this.mode = GadgetMode.docked, this.offset = Offset.zero, this.size = const Size(200, 240)});
  

@override@JsonKey() final  GadgetMode mode;
@override@JsonKey() final  Offset offset;
@override@JsonKey() final  Size size;

/// Create a copy of GadgetLayout
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$GadgetLayoutCopyWith<_GadgetLayout> get copyWith => __$GadgetLayoutCopyWithImpl<_GadgetLayout>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _GadgetLayout&&(identical(other.mode, mode) || other.mode == mode)&&(identical(other.offset, offset) || other.offset == offset)&&(identical(other.size, size) || other.size == size));
}


@override
int get hashCode => Object.hash(runtimeType,mode,offset,size);

@override
String toString() {
  return 'GadgetLayout(mode: $mode, offset: $offset, size: $size)';
}


}

/// @nodoc
abstract mixin class _$GadgetLayoutCopyWith<$Res> implements $GadgetLayoutCopyWith<$Res> {
  factory _$GadgetLayoutCopyWith(_GadgetLayout value, $Res Function(_GadgetLayout) _then) = __$GadgetLayoutCopyWithImpl;
@override @useResult
$Res call({
 GadgetMode mode, Offset offset, Size size
});




}
/// @nodoc
class __$GadgetLayoutCopyWithImpl<$Res>
    implements _$GadgetLayoutCopyWith<$Res> {
  __$GadgetLayoutCopyWithImpl(this._self, this._then);

  final _GadgetLayout _self;
  final $Res Function(_GadgetLayout) _then;

/// Create a copy of GadgetLayout
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? mode = null,Object? offset = null,Object? size = null,}) {
  return _then(_GadgetLayout(
mode: null == mode ? _self.mode : mode // ignore: cast_nullable_to_non_nullable
as GadgetMode,offset: null == offset ? _self.offset : offset // ignore: cast_nullable_to_non_nullable
as Offset,size: null == size ? _self.size : size // ignore: cast_nullable_to_non_nullable
as Size,
  ));
}


}

/// @nodoc
mixin _$Gadgets {

 List<GadgetInfo> get listed; Map<String, GadgetLayout> get layout; String get spaceId; bool get loading; Object? get error;
/// Create a copy of Gadgets
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$GadgetsCopyWith<Gadgets> get copyWith => _$GadgetsCopyWithImpl<Gadgets>(this as Gadgets, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Gadgets&&const DeepCollectionEquality().equals(other.listed, listed)&&const DeepCollectionEquality().equals(other.layout, layout)&&(identical(other.spaceId, spaceId) || other.spaceId == spaceId)&&(identical(other.loading, loading) || other.loading == loading)&&const DeepCollectionEquality().equals(other.error, error));
}


@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(listed),const DeepCollectionEquality().hash(layout),spaceId,loading,const DeepCollectionEquality().hash(error));

@override
String toString() {
  return 'Gadgets(listed: $listed, layout: $layout, spaceId: $spaceId, loading: $loading, error: $error)';
}


}

/// @nodoc
abstract mixin class $GadgetsCopyWith<$Res>  {
  factory $GadgetsCopyWith(Gadgets value, $Res Function(Gadgets) _then) = _$GadgetsCopyWithImpl;
@useResult
$Res call({
 List<GadgetInfo> listed, Map<String, GadgetLayout> layout, String spaceId, bool loading, Object? error
});




}
/// @nodoc
class _$GadgetsCopyWithImpl<$Res>
    implements $GadgetsCopyWith<$Res> {
  _$GadgetsCopyWithImpl(this._self, this._then);

  final Gadgets _self;
  final $Res Function(Gadgets) _then;

/// Create a copy of Gadgets
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? listed = null,Object? layout = null,Object? spaceId = null,Object? loading = null,Object? error = freezed,}) {
  return _then(_self.copyWith(
listed: null == listed ? _self.listed : listed // ignore: cast_nullable_to_non_nullable
as List<GadgetInfo>,layout: null == layout ? _self.layout : layout // ignore: cast_nullable_to_non_nullable
as Map<String, GadgetLayout>,spaceId: null == spaceId ? _self.spaceId : spaceId // ignore: cast_nullable_to_non_nullable
as String,loading: null == loading ? _self.loading : loading // ignore: cast_nullable_to_non_nullable
as bool,error: freezed == error ? _self.error : error ,
  ));
}

}


/// Adds pattern-matching-related methods to [Gadgets].
extension GadgetsPatterns on Gadgets {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Gadgets value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Gadgets() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Gadgets value)  $default,){
final _that = this;
switch (_that) {
case _Gadgets():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Gadgets value)?  $default,){
final _that = this;
switch (_that) {
case _Gadgets() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( List<GadgetInfo> listed,  Map<String, GadgetLayout> layout,  String spaceId,  bool loading,  Object? error)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Gadgets() when $default != null:
return $default(_that.listed,_that.layout,_that.spaceId,_that.loading,_that.error);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( List<GadgetInfo> listed,  Map<String, GadgetLayout> layout,  String spaceId,  bool loading,  Object? error)  $default,) {final _that = this;
switch (_that) {
case _Gadgets():
return $default(_that.listed,_that.layout,_that.spaceId,_that.loading,_that.error);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( List<GadgetInfo> listed,  Map<String, GadgetLayout> layout,  String spaceId,  bool loading,  Object? error)?  $default,) {final _that = this;
switch (_that) {
case _Gadgets() when $default != null:
return $default(_that.listed,_that.layout,_that.spaceId,_that.loading,_that.error);case _:
  return null;

}
}

}

/// @nodoc


class _Gadgets extends Gadgets {
  const _Gadgets({final  List<GadgetInfo> listed = const [], final  Map<String, GadgetLayout> layout = const {}, this.spaceId = '', this.loading = false, this.error}): _listed = listed,_layout = layout,super._();
  

 final  List<GadgetInfo> _listed;
@override@JsonKey() List<GadgetInfo> get listed {
  if (_listed is EqualUnmodifiableListView) return _listed;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_listed);
}

 final  Map<String, GadgetLayout> _layout;
@override@JsonKey() Map<String, GadgetLayout> get layout {
  if (_layout is EqualUnmodifiableMapView) return _layout;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_layout);
}

@override@JsonKey() final  String spaceId;
@override@JsonKey() final  bool loading;
@override final  Object? error;

/// Create a copy of Gadgets
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$GadgetsCopyWith<_Gadgets> get copyWith => __$GadgetsCopyWithImpl<_Gadgets>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _Gadgets&&const DeepCollectionEquality().equals(other._listed, _listed)&&const DeepCollectionEquality().equals(other._layout, _layout)&&(identical(other.spaceId, spaceId) || other.spaceId == spaceId)&&(identical(other.loading, loading) || other.loading == loading)&&const DeepCollectionEquality().equals(other.error, error));
}


@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(_listed),const DeepCollectionEquality().hash(_layout),spaceId,loading,const DeepCollectionEquality().hash(error));

@override
String toString() {
  return 'Gadgets(listed: $listed, layout: $layout, spaceId: $spaceId, loading: $loading, error: $error)';
}


}

/// @nodoc
abstract mixin class _$GadgetsCopyWith<$Res> implements $GadgetsCopyWith<$Res> {
  factory _$GadgetsCopyWith(_Gadgets value, $Res Function(_Gadgets) _then) = __$GadgetsCopyWithImpl;
@override @useResult
$Res call({
 List<GadgetInfo> listed, Map<String, GadgetLayout> layout, String spaceId, bool loading, Object? error
});




}
/// @nodoc
class __$GadgetsCopyWithImpl<$Res>
    implements _$GadgetsCopyWith<$Res> {
  __$GadgetsCopyWithImpl(this._self, this._then);

  final _Gadgets _self;
  final $Res Function(_Gadgets) _then;

/// Create a copy of Gadgets
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? listed = null,Object? layout = null,Object? spaceId = null,Object? loading = null,Object? error = freezed,}) {
  return _then(_Gadgets(
listed: null == listed ? _self._listed : listed // ignore: cast_nullable_to_non_nullable
as List<GadgetInfo>,layout: null == layout ? _self._layout : layout // ignore: cast_nullable_to_non_nullable
as Map<String, GadgetLayout>,spaceId: null == spaceId ? _self.spaceId : spaceId // ignore: cast_nullable_to_non_nullable
as String,loading: null == loading ? _self.loading : loading // ignore: cast_nullable_to_non_nullable
as bool,error: freezed == error ? _self.error : error ,
  ));
}


}

// dart format on
