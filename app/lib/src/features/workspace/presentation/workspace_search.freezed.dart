// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'workspace_search.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$SearchFound {

 List<SearchHit> get items; bool get loading;/// Whether another page may follow.
 bool get more;
/// Create a copy of SearchFound
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SearchFoundCopyWith<SearchFound> get copyWith => _$SearchFoundCopyWithImpl<SearchFound>(this as SearchFound, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SearchFound&&const DeepCollectionEquality().equals(other.items, items)&&(identical(other.loading, loading) || other.loading == loading)&&(identical(other.more, more) || other.more == more));
}


@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(items),loading,more);

@override
String toString() {
  return 'SearchFound(items: $items, loading: $loading, more: $more)';
}


}

/// @nodoc
abstract mixin class $SearchFoundCopyWith<$Res>  {
  factory $SearchFoundCopyWith(SearchFound value, $Res Function(SearchFound) _then) = _$SearchFoundCopyWithImpl;
@useResult
$Res call({
 List<SearchHit> items, bool loading, bool more
});




}
/// @nodoc
class _$SearchFoundCopyWithImpl<$Res>
    implements $SearchFoundCopyWith<$Res> {
  _$SearchFoundCopyWithImpl(this._self, this._then);

  final SearchFound _self;
  final $Res Function(SearchFound) _then;

/// Create a copy of SearchFound
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? items = null,Object? loading = null,Object? more = null,}) {
  return _then(_self.copyWith(
items: null == items ? _self.items : items // ignore: cast_nullable_to_non_nullable
as List<SearchHit>,loading: null == loading ? _self.loading : loading // ignore: cast_nullable_to_non_nullable
as bool,more: null == more ? _self.more : more // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [SearchFound].
extension SearchFoundPatterns on SearchFound {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _SearchFound value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _SearchFound() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _SearchFound value)  $default,){
final _that = this;
switch (_that) {
case _SearchFound():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _SearchFound value)?  $default,){
final _that = this;
switch (_that) {
case _SearchFound() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( List<SearchHit> items,  bool loading,  bool more)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _SearchFound() when $default != null:
return $default(_that.items,_that.loading,_that.more);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( List<SearchHit> items,  bool loading,  bool more)  $default,) {final _that = this;
switch (_that) {
case _SearchFound():
return $default(_that.items,_that.loading,_that.more);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( List<SearchHit> items,  bool loading,  bool more)?  $default,) {final _that = this;
switch (_that) {
case _SearchFound() when $default != null:
return $default(_that.items,_that.loading,_that.more);case _:
  return null;

}
}

}

/// @nodoc


class _SearchFound implements SearchFound {
  const _SearchFound({final  List<SearchHit> items = const [], this.loading = true, this.more = true}): _items = items;
  

 final  List<SearchHit> _items;
@override@JsonKey() List<SearchHit> get items {
  if (_items is EqualUnmodifiableListView) return _items;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_items);
}

@override@JsonKey() final  bool loading;
/// Whether another page may follow.
@override@JsonKey() final  bool more;

/// Create a copy of SearchFound
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$SearchFoundCopyWith<_SearchFound> get copyWith => __$SearchFoundCopyWithImpl<_SearchFound>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _SearchFound&&const DeepCollectionEquality().equals(other._items, _items)&&(identical(other.loading, loading) || other.loading == loading)&&(identical(other.more, more) || other.more == more));
}


@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(_items),loading,more);

@override
String toString() {
  return 'SearchFound(items: $items, loading: $loading, more: $more)';
}


}

/// @nodoc
abstract mixin class _$SearchFoundCopyWith<$Res> implements $SearchFoundCopyWith<$Res> {
  factory _$SearchFoundCopyWith(_SearchFound value, $Res Function(_SearchFound) _then) = __$SearchFoundCopyWithImpl;
@override @useResult
$Res call({
 List<SearchHit> items, bool loading, bool more
});




}
/// @nodoc
class __$SearchFoundCopyWithImpl<$Res>
    implements _$SearchFoundCopyWith<$Res> {
  __$SearchFoundCopyWithImpl(this._self, this._then);

  final _SearchFound _self;
  final $Res Function(_SearchFound) _then;

/// Create a copy of SearchFound
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? items = null,Object? loading = null,Object? more = null,}) {
  return _then(_SearchFound(
items: null == items ? _self._items : items // ignore: cast_nullable_to_non_nullable
as List<SearchHit>,loading: null == loading ? _self.loading : loading // ignore: cast_nullable_to_non_nullable
as bool,more: null == more ? _self.more : more // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

// dart format on
