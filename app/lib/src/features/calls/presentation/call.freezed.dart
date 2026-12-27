// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'call.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$OpenCall implements DiagnosticableTreeMixin {

 DirectCall get call; CallMedia get media;/// What went wrong with [media].
 String get trouble; RtcSession? get session; bool get muted; bool get cameraOff;
/// Create a copy of OpenCall
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$OpenCallCopyWith<OpenCall> get copyWith => _$OpenCallCopyWithImpl<OpenCall>(this as OpenCall, _$identity);


@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  properties
    ..add(DiagnosticsProperty('type', 'OpenCall'))
    ..add(DiagnosticsProperty('call', call))..add(DiagnosticsProperty('media', media))..add(DiagnosticsProperty('trouble', trouble))..add(DiagnosticsProperty('session', session))..add(DiagnosticsProperty('muted', muted))..add(DiagnosticsProperty('cameraOff', cameraOff));
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is OpenCall&&(identical(other.call, call) || other.call == call)&&(identical(other.media, media) || other.media == media)&&(identical(other.trouble, trouble) || other.trouble == trouble)&&(identical(other.session, session) || other.session == session)&&(identical(other.muted, muted) || other.muted == muted)&&(identical(other.cameraOff, cameraOff) || other.cameraOff == cameraOff));
}


@override
int get hashCode => Object.hash(runtimeType,call,media,trouble,session,muted,cameraOff);

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  return 'OpenCall(call: $call, media: $media, trouble: $trouble, session: $session, muted: $muted, cameraOff: $cameraOff)';
}


}

/// @nodoc
abstract mixin class $OpenCallCopyWith<$Res>  {
  factory $OpenCallCopyWith(OpenCall value, $Res Function(OpenCall) _then) = _$OpenCallCopyWithImpl;
@useResult
$Res call({
 DirectCall call, CallMedia media, String trouble, RtcSession? session, bool muted, bool cameraOff
});




}
/// @nodoc
class _$OpenCallCopyWithImpl<$Res>
    implements $OpenCallCopyWith<$Res> {
  _$OpenCallCopyWithImpl(this._self, this._then);

  final OpenCall _self;
  final $Res Function(OpenCall) _then;

/// Create a copy of OpenCall
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? call = null,Object? media = null,Object? trouble = null,Object? session = freezed,Object? muted = null,Object? cameraOff = null,}) {
  return _then(_self.copyWith(
call: null == call ? _self.call : call // ignore: cast_nullable_to_non_nullable
as DirectCall,media: null == media ? _self.media : media // ignore: cast_nullable_to_non_nullable
as CallMedia,trouble: null == trouble ? _self.trouble : trouble // ignore: cast_nullable_to_non_nullable
as String,session: freezed == session ? _self.session : session // ignore: cast_nullable_to_non_nullable
as RtcSession?,muted: null == muted ? _self.muted : muted // ignore: cast_nullable_to_non_nullable
as bool,cameraOff: null == cameraOff ? _self.cameraOff : cameraOff // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [OpenCall].
extension OpenCallPatterns on OpenCall {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _OpenCall value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _OpenCall() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _OpenCall value)  $default,){
final _that = this;
switch (_that) {
case _OpenCall():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _OpenCall value)?  $default,){
final _that = this;
switch (_that) {
case _OpenCall() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( DirectCall call,  CallMedia media,  String trouble,  RtcSession? session,  bool muted,  bool cameraOff)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _OpenCall() when $default != null:
return $default(_that.call,_that.media,_that.trouble,_that.session,_that.muted,_that.cameraOff);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( DirectCall call,  CallMedia media,  String trouble,  RtcSession? session,  bool muted,  bool cameraOff)  $default,) {final _that = this;
switch (_that) {
case _OpenCall():
return $default(_that.call,_that.media,_that.trouble,_that.session,_that.muted,_that.cameraOff);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( DirectCall call,  CallMedia media,  String trouble,  RtcSession? session,  bool muted,  bool cameraOff)?  $default,) {final _that = this;
switch (_that) {
case _OpenCall() when $default != null:
return $default(_that.call,_that.media,_that.trouble,_that.session,_that.muted,_that.cameraOff);case _:
  return null;

}
}

}

/// @nodoc


class _OpenCall with DiagnosticableTreeMixin implements OpenCall {
  const _OpenCall({required this.call, this.media = CallMedia.none, this.trouble = '', this.session, this.muted = false, this.cameraOff = false});
  

@override final  DirectCall call;
@override@JsonKey() final  CallMedia media;
/// What went wrong with [media].
@override@JsonKey() final  String trouble;
@override final  RtcSession? session;
@override@JsonKey() final  bool muted;
@override@JsonKey() final  bool cameraOff;

/// Create a copy of OpenCall
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$OpenCallCopyWith<_OpenCall> get copyWith => __$OpenCallCopyWithImpl<_OpenCall>(this, _$identity);


@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  properties
    ..add(DiagnosticsProperty('type', 'OpenCall'))
    ..add(DiagnosticsProperty('call', call))..add(DiagnosticsProperty('media', media))..add(DiagnosticsProperty('trouble', trouble))..add(DiagnosticsProperty('session', session))..add(DiagnosticsProperty('muted', muted))..add(DiagnosticsProperty('cameraOff', cameraOff));
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _OpenCall&&(identical(other.call, call) || other.call == call)&&(identical(other.media, media) || other.media == media)&&(identical(other.trouble, trouble) || other.trouble == trouble)&&(identical(other.session, session) || other.session == session)&&(identical(other.muted, muted) || other.muted == muted)&&(identical(other.cameraOff, cameraOff) || other.cameraOff == cameraOff));
}


@override
int get hashCode => Object.hash(runtimeType,call,media,trouble,session,muted,cameraOff);

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  return 'OpenCall(call: $call, media: $media, trouble: $trouble, session: $session, muted: $muted, cameraOff: $cameraOff)';
}


}

/// @nodoc
abstract mixin class _$OpenCallCopyWith<$Res> implements $OpenCallCopyWith<$Res> {
  factory _$OpenCallCopyWith(_OpenCall value, $Res Function(_OpenCall) _then) = __$OpenCallCopyWithImpl;
@override @useResult
$Res call({
 DirectCall call, CallMedia media, String trouble, RtcSession? session, bool muted, bool cameraOff
});




}
/// @nodoc
class __$OpenCallCopyWithImpl<$Res>
    implements _$OpenCallCopyWith<$Res> {
  __$OpenCallCopyWithImpl(this._self, this._then);

  final _OpenCall _self;
  final $Res Function(_OpenCall) _then;

/// Create a copy of OpenCall
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? call = null,Object? media = null,Object? trouble = null,Object? session = freezed,Object? muted = null,Object? cameraOff = null,}) {
  return _then(_OpenCall(
call: null == call ? _self.call : call // ignore: cast_nullable_to_non_nullable
as DirectCall,media: null == media ? _self.media : media // ignore: cast_nullable_to_non_nullable
as CallMedia,trouble: null == trouble ? _self.trouble : trouble // ignore: cast_nullable_to_non_nullable
as String,session: freezed == session ? _self.session : session // ignore: cast_nullable_to_non_nullable
as RtcSession?,muted: null == muted ? _self.muted : muted // ignore: cast_nullable_to_non_nullable
as bool,cameraOff: null == cameraOff ? _self.cameraOff : cameraOff // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

// dart format on
