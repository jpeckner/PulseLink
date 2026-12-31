// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'readings_chart_state.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$ReadingsChartState {

 ChartRange get range;/// The time at the chart's left edge.
 DateTime get from;/// The time at its right edge.
 DateTime get to;/// Whether it ends now, and follows new readings as they're stored.
 bool get isLatest;/// Whether there may be readings before [from].
 bool get canShowEarlier; ReadingsChartContent get content;
/// Create a copy of ReadingsChartState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ReadingsChartStateCopyWith<ReadingsChartState> get copyWith => _$ReadingsChartStateCopyWithImpl<ReadingsChartState>(this as ReadingsChartState, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as ReadingsChartState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ReadingsChartState&&(identical(other.range, _this.range) || other.range == _this.range)&&(identical(other.from, _this.from) || other.from == _this.from)&&(identical(other.to, _this.to) || other.to == _this.to)&&(identical(other.isLatest, _this.isLatest) || other.isLatest == _this.isLatest)&&(identical(other.canShowEarlier, _this.canShowEarlier) || other.canShowEarlier == _this.canShowEarlier)&&(identical(other.content, _this.content) || other.content == _this.content));
}


@override
int get hashCode {
  final _this = this as ReadingsChartState;
  return Object.hash(runtimeType,_this.range,_this.from,_this.to,_this.isLatest,_this.canShowEarlier,_this.content);
}

@override
String toString() {
  final _this = this as ReadingsChartState;
  return 'ReadingsChartState(range: ${_this.range}, from: ${_this.from}, to: ${_this.to}, isLatest: ${_this.isLatest}, canShowEarlier: ${_this.canShowEarlier}, content: ${_this.content})';
}


}

/// @nodoc
abstract mixin class $ReadingsChartStateCopyWith<$Res>  {
  factory $ReadingsChartStateCopyWith(ReadingsChartState value, $Res Function(ReadingsChartState) _then) = _$ReadingsChartStateCopyWithImpl;
@useResult
$Res call({
 ChartRange range, DateTime from, DateTime to, bool isLatest, bool canShowEarlier, ReadingsChartContent content
});


$ReadingsChartContentCopyWith<$Res> get content;

}
/// @nodoc
class _$ReadingsChartStateCopyWithImpl<$Res>
    implements $ReadingsChartStateCopyWith<$Res> {
  _$ReadingsChartStateCopyWithImpl(this._self, this._then);

  final ReadingsChartState _self;
  final $Res Function(ReadingsChartState) _then;

/// Create a copy of ReadingsChartState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? range = null,Object? from = null,Object? to = null,Object? isLatest = null,Object? canShowEarlier = null,Object? content = null,}) {
  return _then(ReadingsChartState(
range: null == range ? _self.range : range // ignore: cast_nullable_to_non_nullable
as ChartRange,from: null == from ? _self.from : from // ignore: cast_nullable_to_non_nullable
as DateTime,to: null == to ? _self.to : to // ignore: cast_nullable_to_non_nullable
as DateTime,isLatest: null == isLatest ? _self.isLatest : isLatest // ignore: cast_nullable_to_non_nullable
as bool,canShowEarlier: null == canShowEarlier ? _self.canShowEarlier : canShowEarlier // ignore: cast_nullable_to_non_nullable
as bool,content: null == content ? _self.content : content // ignore: cast_nullable_to_non_nullable
as ReadingsChartContent,
  ));
}
/// Create a copy of ReadingsChartState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ReadingsChartContentCopyWith<$Res> get content {
  
  return $ReadingsChartContentCopyWith<$Res>(_self.content, (value) {
    return _then(_self.copyWith(content: value));
  });
}
}


/// Adds pattern-matching-related methods to [ReadingsChartState].
extension ReadingsChartStatePatterns on ReadingsChartState {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ReadingsChartState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ReadingsChartState() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ReadingsChartState value)  $default,){
final _that = this;
switch (_that) {
case _ReadingsChartState():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ReadingsChartState value)?  $default,){
final _that = this;
switch (_that) {
case _ReadingsChartState() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( ChartRange range,  DateTime from,  DateTime to,  bool isLatest,  bool canShowEarlier,  ReadingsChartContent content)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ReadingsChartState() when $default != null:
return $default(_that.range,_that.from,_that.to,_that.isLatest,_that.canShowEarlier,_that.content);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( ChartRange range,  DateTime from,  DateTime to,  bool isLatest,  bool canShowEarlier,  ReadingsChartContent content)  $default,) {final _that = this;
switch (_that) {
case _ReadingsChartState():
return $default(_that.range,_that.from,_that.to,_that.isLatest,_that.canShowEarlier,_that.content);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( ChartRange range,  DateTime from,  DateTime to,  bool isLatest,  bool canShowEarlier,  ReadingsChartContent content)?  $default,) {final _that = this;
switch (_that) {
case _ReadingsChartState() when $default != null:
return $default(_that.range,_that.from,_that.to,_that.isLatest,_that.canShowEarlier,_that.content);case _:
  return null;

}
}

}

/// @nodoc


class _ReadingsChartState implements ReadingsChartState {
  const _ReadingsChartState({required this.range, required this.from, required this.to, required this.isLatest, required this.canShowEarlier, required this.content});
  

@override final  ChartRange range;
/// The time at the chart's left edge.
@override final  DateTime from;
/// The time at its right edge.
@override final  DateTime to;
/// Whether it ends now, and follows new readings as they're stored.
@override final  bool isLatest;
/// Whether there may be readings before [from].
@override final  bool canShowEarlier;
@override final  ReadingsChartContent content;

/// Create a copy of ReadingsChartState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ReadingsChartStateCopyWith<_ReadingsChartState> get copyWith => __$ReadingsChartStateCopyWithImpl<_ReadingsChartState>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ReadingsChartState&&(identical(other.range, range) || other.range == range)&&(identical(other.from, from) || other.from == from)&&(identical(other.to, to) || other.to == to)&&(identical(other.isLatest, isLatest) || other.isLatest == isLatest)&&(identical(other.canShowEarlier, canShowEarlier) || other.canShowEarlier == canShowEarlier)&&(identical(other.content, content) || other.content == content));
}


@override
int get hashCode {
    return Object.hash(runtimeType,range,from,to,isLatest,canShowEarlier,content);
}

@override
String toString() {
    return 'ReadingsChartState(range: $range, from: $from, to: $to, isLatest: $isLatest, canShowEarlier: $canShowEarlier, content: $content)';
}


}

/// @nodoc
abstract mixin class _$ReadingsChartStateCopyWith<$Res> implements $ReadingsChartStateCopyWith<$Res> {
  factory _$ReadingsChartStateCopyWith(_ReadingsChartState value, $Res Function(_ReadingsChartState) _then) = __$ReadingsChartStateCopyWithImpl;
@override @useResult
$Res call({
 ChartRange range, DateTime from, DateTime to, bool isLatest, bool canShowEarlier, ReadingsChartContent content
});


@override $ReadingsChartContentCopyWith<$Res> get content;

}
/// @nodoc
class __$ReadingsChartStateCopyWithImpl<$Res>
    implements _$ReadingsChartStateCopyWith<$Res> {
  __$ReadingsChartStateCopyWithImpl(this._self, this._then);

  final _ReadingsChartState _self;
  final $Res Function(_ReadingsChartState) _then;

/// Create a copy of ReadingsChartState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? range = null,Object? from = null,Object? to = null,Object? isLatest = null,Object? canShowEarlier = null,Object? content = null,}) {
  return _then(_ReadingsChartState(
range: null == range ? _self.range : range // ignore: cast_nullable_to_non_nullable
as ChartRange,from: null == from ? _self.from : from // ignore: cast_nullable_to_non_nullable
as DateTime,to: null == to ? _self.to : to // ignore: cast_nullable_to_non_nullable
as DateTime,isLatest: null == isLatest ? _self.isLatest : isLatest // ignore: cast_nullable_to_non_nullable
as bool,canShowEarlier: null == canShowEarlier ? _self.canShowEarlier : canShowEarlier // ignore: cast_nullable_to_non_nullable
as bool,content: null == content ? _self.content : content // ignore: cast_nullable_to_non_nullable
as ReadingsChartContent,
  ));
}

/// Create a copy of ReadingsChartState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ReadingsChartContentCopyWith<$Res> get content {
  
  return $ReadingsChartContentCopyWith<$Res>(_self.content, (value) {
    return _then(_self.copyWith(content: value));
  });
}
}

/// @nodoc
mixin _$ReadingsChartContent {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ReadingsChartContent);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'ReadingsChartContent()';
}


}

/// @nodoc
class $ReadingsChartContentCopyWith<$Res>  {
$ReadingsChartContentCopyWith(ReadingsChartContent _, $Res Function(ReadingsChartContent) __);
}


/// Adds pattern-matching-related methods to [ReadingsChartContent].
extension ReadingsChartContentPatterns on ReadingsChartContent {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( ReadingsChartLoading value)?  loading,TResult Function( ReadingsChartLoaded value)?  loaded,TResult Function( ReadingsChartFailed value)?  failed,required TResult orElse(),}){
final _that = this;
switch (_that) {
case ReadingsChartLoading() when loading != null:
return loading(_that);case ReadingsChartLoaded() when loaded != null:
return loaded(_that);case ReadingsChartFailed() when failed != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( ReadingsChartLoading value)  loading,required TResult Function( ReadingsChartLoaded value)  loaded,required TResult Function( ReadingsChartFailed value)  failed,}){
final _that = this;
switch (_that) {
case ReadingsChartLoading():
return loading(_that);case ReadingsChartLoaded():
return loaded(_that);case ReadingsChartFailed():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( ReadingsChartLoading value)?  loading,TResult? Function( ReadingsChartLoaded value)?  loaded,TResult? Function( ReadingsChartFailed value)?  failed,}){
final _that = this;
switch (_that) {
case ReadingsChartLoading() when loading != null:
return loading(_that);case ReadingsChartLoaded() when loaded != null:
return loaded(_that);case ReadingsChartFailed() when failed != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function()?  loading,TResult Function( HeartRateHistory history)?  loaded,TResult Function()?  failed,required TResult orElse(),}) {final _that = this;
switch (_that) {
case ReadingsChartLoading() when loading != null:
return loading();case ReadingsChartLoaded() when loaded != null:
return loaded(_that.history);case ReadingsChartFailed() when failed != null:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function()  loading,required TResult Function( HeartRateHistory history)  loaded,required TResult Function()  failed,}) {final _that = this;
switch (_that) {
case ReadingsChartLoading():
return loading();case ReadingsChartLoaded():
return loaded(_that.history);case ReadingsChartFailed():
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function()?  loading,TResult? Function( HeartRateHistory history)?  loaded,TResult? Function()?  failed,}) {final _that = this;
switch (_that) {
case ReadingsChartLoading() when loading != null:
return loading();case ReadingsChartLoaded() when loaded != null:
return loaded(_that.history);case ReadingsChartFailed() when failed != null:
return failed();case _:
  return null;

}
}

}

/// @nodoc


class ReadingsChartLoading implements ReadingsChartContent {
  const ReadingsChartLoading();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ReadingsChartLoading);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'ReadingsChartContent.loading()';
}


}




/// @nodoc


class ReadingsChartLoaded implements ReadingsChartContent {
  const ReadingsChartLoaded(this.history);
  

 final  HeartRateHistory history;

/// Create a copy of ReadingsChartContent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ReadingsChartLoadedCopyWith<ReadingsChartLoaded> get copyWith => _$ReadingsChartLoadedCopyWithImpl<ReadingsChartLoaded>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ReadingsChartLoaded&&(identical(other.history, history) || other.history == history));
}


@override
int get hashCode {
    return Object.hash(runtimeType,history);
}

@override
String toString() {
    return 'ReadingsChartContent.loaded(history: $history)';
}


}

/// @nodoc
abstract mixin class $ReadingsChartLoadedCopyWith<$Res> implements $ReadingsChartContentCopyWith<$Res> {
  factory $ReadingsChartLoadedCopyWith(ReadingsChartLoaded value, $Res Function(ReadingsChartLoaded) _then) = _$ReadingsChartLoadedCopyWithImpl;
@useResult
$Res call({
 HeartRateHistory history
});




}
/// @nodoc
class _$ReadingsChartLoadedCopyWithImpl<$Res>
    implements $ReadingsChartLoadedCopyWith<$Res> {
  _$ReadingsChartLoadedCopyWithImpl(this._self, this._then);

  final ReadingsChartLoaded _self;
  final $Res Function(ReadingsChartLoaded) _then;

/// Create a copy of ReadingsChartContent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? history = null,}) {
  return _then(ReadingsChartLoaded(
null == history ? _self.history : history // ignore: cast_nullable_to_non_nullable
as HeartRateHistory,
  ));
}


}

/// @nodoc


class ReadingsChartFailed implements ReadingsChartContent {
  const ReadingsChartFailed();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ReadingsChartFailed);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'ReadingsChartContent.failed()';
}


}




// dart format on
