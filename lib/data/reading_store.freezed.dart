// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'reading_store.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$ReadingStoreQuery<T> {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ReadingStoreQuery<T>);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'ReadingStoreQuery<$T>()';
}


}

/// @nodoc
class $ReadingStoreQueryCopyWith<T,$Res>  {
$ReadingStoreQueryCopyWith(ReadingStoreQuery<T> _, $Res Function(ReadingStoreQuery<T>) __);
}


/// Adds pattern-matching-related methods to [ReadingStoreQuery].
extension ReadingStoreQueryPatterns<T> on ReadingStoreQuery<T> {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( ReadingStoreLoaded<T> value)?  loaded,TResult Function( ReadingStoreQueryFailed<T> value)?  failed,required TResult orElse(),}){
final _that = this;
switch (_that) {
case ReadingStoreLoaded() when loaded != null:
return loaded(_that);case ReadingStoreQueryFailed() when failed != null:
return failed(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( ReadingStoreLoaded<T> value)  loaded,required TResult Function( ReadingStoreQueryFailed<T> value)  failed,}){
final _that = this;
switch (_that) {
case ReadingStoreLoaded():
return loaded(_that);case ReadingStoreQueryFailed():
return failed(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( ReadingStoreLoaded<T> value)?  loaded,TResult? Function( ReadingStoreQueryFailed<T> value)?  failed,}){
final _that = this;
switch (_that) {
case ReadingStoreLoaded() when loaded != null:
return loaded(_that);case ReadingStoreQueryFailed() when failed != null:
return failed(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( List<T> items)?  loaded,TResult Function()?  failed,required TResult orElse(),}) {final _that = this;
switch (_that) {
case ReadingStoreLoaded() when loaded != null:
return loaded(_that.items);case ReadingStoreQueryFailed() when failed != null:
return failed();case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( List<T> items)  loaded,required TResult Function()  failed,}) {final _that = this;
switch (_that) {
case ReadingStoreLoaded():
return loaded(_that.items);case ReadingStoreQueryFailed():
return failed();}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( List<T> items)?  loaded,TResult? Function()?  failed,}) {final _that = this;
switch (_that) {
case ReadingStoreLoaded() when loaded != null:
return loaded(_that.items);case ReadingStoreQueryFailed() when failed != null:
return failed();case _:
  return null;

}
}

}

/// @nodoc


class ReadingStoreLoaded<T> implements ReadingStoreQuery<T> {
  const ReadingStoreLoaded( List<T> items): _items = items;
  

 final  List<T> _items;
 List<T> get items {
  if (_items is EqualUnmodifiableListView) return _items;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_items);
}


/// Create a copy of ReadingStoreQuery
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ReadingStoreLoadedCopyWith<T, ReadingStoreLoaded<T>> get copyWith => _$ReadingStoreLoadedCopyWithImpl<T, ReadingStoreLoaded<T>>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ReadingStoreLoaded<T>&&const DeepCollectionEquality().equals(other.items, _items));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_items));
}

@override
String toString() {
    return 'ReadingStoreQuery<$T>.loaded(items: $items)';
}


}

/// @nodoc
abstract mixin class $ReadingStoreLoadedCopyWith<T,$Res> implements $ReadingStoreQueryCopyWith<T, $Res> {
  factory $ReadingStoreLoadedCopyWith(ReadingStoreLoaded<T> value, $Res Function(ReadingStoreLoaded<T>) _then) = _$ReadingStoreLoadedCopyWithImpl;
@useResult
$Res call({
 List<T> items
});




}
/// @nodoc
class _$ReadingStoreLoadedCopyWithImpl<T,$Res>
    implements $ReadingStoreLoadedCopyWith<T, $Res> {
  _$ReadingStoreLoadedCopyWithImpl(this._self, this._then);

  final ReadingStoreLoaded<T> _self;
  final $Res Function(ReadingStoreLoaded<T>) _then;

/// Create a copy of ReadingStoreQuery
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? items = null,}) {
  return _then(ReadingStoreLoaded<T>(
null == items ? _self._items : items // ignore: cast_nullable_to_non_nullable
as List<T>,
  ));
}


}

/// @nodoc


class ReadingStoreQueryFailed<T> implements ReadingStoreQuery<T> {
  const ReadingStoreQueryFailed();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ReadingStoreQueryFailed<T>);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'ReadingStoreQuery<$T>.failed()';
}


}




// dart format on
