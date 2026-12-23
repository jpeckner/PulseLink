// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'heart_rate_history.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$HeartRateSpan {

/// When the stretch's first reading was measured.
 DateTime get firstAt;/// When its last reading was measured: [firstAt], if it has only one.
 DateTime get lastAt; BeatsPerMinute get lowest;/// The mean of its readings, in beats per minute.
 double get average; BeatsPerMinute get highest;
/// Create a copy of HeartRateSpan
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$HeartRateSpanCopyWith<HeartRateSpan> get copyWith => _$HeartRateSpanCopyWithImpl<HeartRateSpan>(this as HeartRateSpan, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as HeartRateSpan;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is HeartRateSpan&&(identical(other.firstAt, _this.firstAt) || other.firstAt == _this.firstAt)&&(identical(other.lastAt, _this.lastAt) || other.lastAt == _this.lastAt)&&(identical(other.lowest, _this.lowest) || other.lowest == _this.lowest)&&(identical(other.average, _this.average) || other.average == _this.average)&&(identical(other.highest, _this.highest) || other.highest == _this.highest));
}


@override
int get hashCode {
  final _this = this as HeartRateSpan;
  return Object.hash(runtimeType,_this.firstAt,_this.lastAt,_this.lowest,_this.average,_this.highest);
}

@override
String toString() {
  final _this = this as HeartRateSpan;
  return 'HeartRateSpan(firstAt: ${_this.firstAt}, lastAt: ${_this.lastAt}, lowest: ${_this.lowest}, average: ${_this.average}, highest: ${_this.highest})';
}


}

/// @nodoc
abstract mixin class $HeartRateSpanCopyWith<$Res>  {
  factory $HeartRateSpanCopyWith(HeartRateSpan value, $Res Function(HeartRateSpan) _then) = _$HeartRateSpanCopyWithImpl;
@useResult
$Res call({
 DateTime firstAt, DateTime lastAt, BeatsPerMinute lowest, double average, BeatsPerMinute highest
});




}
/// @nodoc
class _$HeartRateSpanCopyWithImpl<$Res>
    implements $HeartRateSpanCopyWith<$Res> {
  _$HeartRateSpanCopyWithImpl(this._self, this._then);

  final HeartRateSpan _self;
  final $Res Function(HeartRateSpan) _then;

/// Create a copy of HeartRateSpan
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? firstAt = null,Object? lastAt = null,Object? lowest = null,Object? average = null,Object? highest = null,}) {
  return _then(HeartRateSpan(
firstAt: null == firstAt ? _self.firstAt : firstAt // ignore: cast_nullable_to_non_nullable
as DateTime,lastAt: null == lastAt ? _self.lastAt : lastAt // ignore: cast_nullable_to_non_nullable
as DateTime,lowest: null == lowest ? _self.lowest : lowest // ignore: cast_nullable_to_non_nullable
as BeatsPerMinute,average: null == average ? _self.average : average // ignore: cast_nullable_to_non_nullable
as double,highest: null == highest ? _self.highest : highest // ignore: cast_nullable_to_non_nullable
as BeatsPerMinute,
  ));
}

}


/// Adds pattern-matching-related methods to [HeartRateSpan].
extension HeartRateSpanPatterns on HeartRateSpan {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _HeartRateSpan value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _HeartRateSpan() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _HeartRateSpan value)  $default,){
final _that = this;
switch (_that) {
case _HeartRateSpan():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _HeartRateSpan value)?  $default,){
final _that = this;
switch (_that) {
case _HeartRateSpan() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( DateTime firstAt,  DateTime lastAt,  BeatsPerMinute lowest,  double average,  BeatsPerMinute highest)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _HeartRateSpan() when $default != null:
return $default(_that.firstAt,_that.lastAt,_that.lowest,_that.average,_that.highest);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( DateTime firstAt,  DateTime lastAt,  BeatsPerMinute lowest,  double average,  BeatsPerMinute highest)  $default,) {final _that = this;
switch (_that) {
case _HeartRateSpan():
return $default(_that.firstAt,_that.lastAt,_that.lowest,_that.average,_that.highest);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( DateTime firstAt,  DateTime lastAt,  BeatsPerMinute lowest,  double average,  BeatsPerMinute highest)?  $default,) {final _that = this;
switch (_that) {
case _HeartRateSpan() when $default != null:
return $default(_that.firstAt,_that.lastAt,_that.lowest,_that.average,_that.highest);case _:
  return null;

}
}

}

/// @nodoc


class _HeartRateSpan implements HeartRateSpan {
  const _HeartRateSpan({required this.firstAt, required this.lastAt, required this.lowest, required this.average, required this.highest});
  

/// When the stretch's first reading was measured.
@override final  DateTime firstAt;
/// When its last reading was measured: [firstAt], if it has only one.
@override final  DateTime lastAt;
@override final  BeatsPerMinute lowest;
/// The mean of its readings, in beats per minute.
@override final  double average;
@override final  BeatsPerMinute highest;

/// Create a copy of HeartRateSpan
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$HeartRateSpanCopyWith<_HeartRateSpan> get copyWith => __$HeartRateSpanCopyWithImpl<_HeartRateSpan>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _HeartRateSpan&&(identical(other.firstAt, firstAt) || other.firstAt == firstAt)&&(identical(other.lastAt, lastAt) || other.lastAt == lastAt)&&(identical(other.lowest, lowest) || other.lowest == lowest)&&(identical(other.average, average) || other.average == average)&&(identical(other.highest, highest) || other.highest == highest));
}


@override
int get hashCode {
    return Object.hash(runtimeType,firstAt,lastAt,lowest,average,highest);
}

@override
String toString() {
    return 'HeartRateSpan(firstAt: $firstAt, lastAt: $lastAt, lowest: $lowest, average: $average, highest: $highest)';
}


}

/// @nodoc
abstract mixin class _$HeartRateSpanCopyWith<$Res> implements $HeartRateSpanCopyWith<$Res> {
  factory _$HeartRateSpanCopyWith(_HeartRateSpan value, $Res Function(_HeartRateSpan) _then) = __$HeartRateSpanCopyWithImpl;
@override @useResult
$Res call({
 DateTime firstAt, DateTime lastAt, BeatsPerMinute lowest, double average, BeatsPerMinute highest
});




}
/// @nodoc
class __$HeartRateSpanCopyWithImpl<$Res>
    implements _$HeartRateSpanCopyWith<$Res> {
  __$HeartRateSpanCopyWithImpl(this._self, this._then);

  final _HeartRateSpan _self;
  final $Res Function(_HeartRateSpan) _then;

/// Create a copy of HeartRateSpan
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? firstAt = null,Object? lastAt = null,Object? lowest = null,Object? average = null,Object? highest = null,}) {
  return _then(_HeartRateSpan(
firstAt: null == firstAt ? _self.firstAt : firstAt // ignore: cast_nullable_to_non_nullable
as DateTime,lastAt: null == lastAt ? _self.lastAt : lastAt // ignore: cast_nullable_to_non_nullable
as DateTime,lowest: null == lowest ? _self.lowest : lowest // ignore: cast_nullable_to_non_nullable
as BeatsPerMinute,average: null == average ? _self.average : average // ignore: cast_nullable_to_non_nullable
as double,highest: null == highest ? _self.highest : highest // ignore: cast_nullable_to_non_nullable
as BeatsPerMinute,
  ));
}


}

/// @nodoc
mixin _$HeartRateGap {

/// When the last reading before it was measured.
 DateTime get start;/// When the first reading after it was measured.
 DateTime get end; HeartRateGapReason get reason;
/// Create a copy of HeartRateGap
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$HeartRateGapCopyWith<HeartRateGap> get copyWith => _$HeartRateGapCopyWithImpl<HeartRateGap>(this as HeartRateGap, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as HeartRateGap;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is HeartRateGap&&(identical(other.start, _this.start) || other.start == _this.start)&&(identical(other.end, _this.end) || other.end == _this.end)&&(identical(other.reason, _this.reason) || other.reason == _this.reason));
}


@override
int get hashCode {
  final _this = this as HeartRateGap;
  return Object.hash(runtimeType,_this.start,_this.end,_this.reason);
}

@override
String toString() {
  final _this = this as HeartRateGap;
  return 'HeartRateGap(start: ${_this.start}, end: ${_this.end}, reason: ${_this.reason})';
}


}

/// @nodoc
abstract mixin class $HeartRateGapCopyWith<$Res>  {
  factory $HeartRateGapCopyWith(HeartRateGap value, $Res Function(HeartRateGap) _then) = _$HeartRateGapCopyWithImpl;
@useResult
$Res call({
 DateTime start, DateTime end, HeartRateGapReason reason
});




}
/// @nodoc
class _$HeartRateGapCopyWithImpl<$Res>
    implements $HeartRateGapCopyWith<$Res> {
  _$HeartRateGapCopyWithImpl(this._self, this._then);

  final HeartRateGap _self;
  final $Res Function(HeartRateGap) _then;

/// Create a copy of HeartRateGap
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? start = null,Object? end = null,Object? reason = null,}) {
  return _then(HeartRateGap(
start: null == start ? _self.start : start // ignore: cast_nullable_to_non_nullable
as DateTime,end: null == end ? _self.end : end // ignore: cast_nullable_to_non_nullable
as DateTime,reason: null == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as HeartRateGapReason,
  ));
}

}


/// Adds pattern-matching-related methods to [HeartRateGap].
extension HeartRateGapPatterns on HeartRateGap {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _HeartRateGap value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _HeartRateGap() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _HeartRateGap value)  $default,){
final _that = this;
switch (_that) {
case _HeartRateGap():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _HeartRateGap value)?  $default,){
final _that = this;
switch (_that) {
case _HeartRateGap() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( DateTime start,  DateTime end,  HeartRateGapReason reason)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _HeartRateGap() when $default != null:
return $default(_that.start,_that.end,_that.reason);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( DateTime start,  DateTime end,  HeartRateGapReason reason)  $default,) {final _that = this;
switch (_that) {
case _HeartRateGap():
return $default(_that.start,_that.end,_that.reason);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( DateTime start,  DateTime end,  HeartRateGapReason reason)?  $default,) {final _that = this;
switch (_that) {
case _HeartRateGap() when $default != null:
return $default(_that.start,_that.end,_that.reason);case _:
  return null;

}
}

}

/// @nodoc


class _HeartRateGap implements HeartRateGap {
  const _HeartRateGap({required this.start, required this.end, required this.reason});
  

/// When the last reading before it was measured.
@override final  DateTime start;
/// When the first reading after it was measured.
@override final  DateTime end;
@override final  HeartRateGapReason reason;

/// Create a copy of HeartRateGap
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$HeartRateGapCopyWith<_HeartRateGap> get copyWith => __$HeartRateGapCopyWithImpl<_HeartRateGap>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _HeartRateGap&&(identical(other.start, start) || other.start == start)&&(identical(other.end, end) || other.end == end)&&(identical(other.reason, reason) || other.reason == reason));
}


@override
int get hashCode {
    return Object.hash(runtimeType,start,end,reason);
}

@override
String toString() {
    return 'HeartRateGap(start: $start, end: $end, reason: $reason)';
}


}

/// @nodoc
abstract mixin class _$HeartRateGapCopyWith<$Res> implements $HeartRateGapCopyWith<$Res> {
  factory _$HeartRateGapCopyWith(_HeartRateGap value, $Res Function(_HeartRateGap) _then) = __$HeartRateGapCopyWithImpl;
@override @useResult
$Res call({
 DateTime start, DateTime end, HeartRateGapReason reason
});




}
/// @nodoc
class __$HeartRateGapCopyWithImpl<$Res>
    implements _$HeartRateGapCopyWith<$Res> {
  __$HeartRateGapCopyWithImpl(this._self, this._then);

  final _HeartRateGap _self;
  final $Res Function(_HeartRateGap) _then;

/// Create a copy of HeartRateGap
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? start = null,Object? end = null,Object? reason = null,}) {
  return _then(_HeartRateGap(
start: null == start ? _self.start : start // ignore: cast_nullable_to_non_nullable
as DateTime,end: null == end ? _self.end : end // ignore: cast_nullable_to_non_nullable
as DateTime,reason: null == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as HeartRateGapReason,
  ));
}


}

/// @nodoc
mixin _$HeartRateHistory {

/// Stretches with no gap in them, oldest first. None is empty.
 List<List<HeartRateSpan>> get runs;/// The gaps between [runs], oldest first: one fewer than there are runs.
 List<HeartRateGap> get gaps;
/// Create a copy of HeartRateHistory
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$HeartRateHistoryCopyWith<HeartRateHistory> get copyWith => _$HeartRateHistoryCopyWithImpl<HeartRateHistory>(this as HeartRateHistory, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as HeartRateHistory;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is HeartRateHistory&&const DeepCollectionEquality().equals(other.runs, _this.runs)&&const DeepCollectionEquality().equals(other.gaps, _this.gaps));
}


@override
int get hashCode {
  final _this = this as HeartRateHistory;
  return Object.hash(runtimeType,const DeepCollectionEquality().hash(_this.runs),const DeepCollectionEquality().hash(_this.gaps));
}

@override
String toString() {
  final _this = this as HeartRateHistory;
  return 'HeartRateHistory(runs: ${_this.runs}, gaps: ${_this.gaps})';
}


}

/// @nodoc
abstract mixin class $HeartRateHistoryCopyWith<$Res>  {
  factory $HeartRateHistoryCopyWith(HeartRateHistory value, $Res Function(HeartRateHistory) _then) = _$HeartRateHistoryCopyWithImpl;
@useResult
$Res call({
 List<List<HeartRateSpan>> runs, List<HeartRateGap> gaps
});




}
/// @nodoc
class _$HeartRateHistoryCopyWithImpl<$Res>
    implements $HeartRateHistoryCopyWith<$Res> {
  _$HeartRateHistoryCopyWithImpl(this._self, this._then);

  final HeartRateHistory _self;
  final $Res Function(HeartRateHistory) _then;

/// Create a copy of HeartRateHistory
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? runs = null,Object? gaps = null,}) {
  return _then(HeartRateHistory(
runs: null == runs ? _self.runs : runs // ignore: cast_nullable_to_non_nullable
as List<List<HeartRateSpan>>,gaps: null == gaps ? _self.gaps : gaps // ignore: cast_nullable_to_non_nullable
as List<HeartRateGap>,
  ));
}

}


/// Adds pattern-matching-related methods to [HeartRateHistory].
extension HeartRateHistoryPatterns on HeartRateHistory {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _HeartRateHistory value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _HeartRateHistory() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _HeartRateHistory value)  $default,){
final _that = this;
switch (_that) {
case _HeartRateHistory():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _HeartRateHistory value)?  $default,){
final _that = this;
switch (_that) {
case _HeartRateHistory() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( List<List<HeartRateSpan>> runs,  List<HeartRateGap> gaps)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _HeartRateHistory() when $default != null:
return $default(_that.runs,_that.gaps);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( List<List<HeartRateSpan>> runs,  List<HeartRateGap> gaps)  $default,) {final _that = this;
switch (_that) {
case _HeartRateHistory():
return $default(_that.runs,_that.gaps);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( List<List<HeartRateSpan>> runs,  List<HeartRateGap> gaps)?  $default,) {final _that = this;
switch (_that) {
case _HeartRateHistory() when $default != null:
return $default(_that.runs,_that.gaps);case _:
  return null;

}
}

}

/// @nodoc


class _HeartRateHistory implements HeartRateHistory {
  const _HeartRateHistory({required  List<List<HeartRateSpan>> runs, required  List<HeartRateGap> gaps}): _runs = runs,_gaps = gaps;
  

/// Stretches with no gap in them, oldest first. None is empty.
 final  List<List<HeartRateSpan>> _runs;
/// Stretches with no gap in them, oldest first. None is empty.
@override List<List<HeartRateSpan>> get runs {
  if (_runs is EqualUnmodifiableListView) return _runs;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_runs);
}

/// The gaps between [runs], oldest first: one fewer than there are runs.
 final  List<HeartRateGap> _gaps;
/// The gaps between [runs], oldest first: one fewer than there are runs.
@override List<HeartRateGap> get gaps {
  if (_gaps is EqualUnmodifiableListView) return _gaps;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_gaps);
}


/// Create a copy of HeartRateHistory
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$HeartRateHistoryCopyWith<_HeartRateHistory> get copyWith => __$HeartRateHistoryCopyWithImpl<_HeartRateHistory>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _HeartRateHistory&&const DeepCollectionEquality().equals(other.runs, _runs)&&const DeepCollectionEquality().equals(other.gaps, _gaps));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_runs),const DeepCollectionEquality().hash(_gaps));
}

@override
String toString() {
    return 'HeartRateHistory(runs: $runs, gaps: $gaps)';
}


}

/// @nodoc
abstract mixin class _$HeartRateHistoryCopyWith<$Res> implements $HeartRateHistoryCopyWith<$Res> {
  factory _$HeartRateHistoryCopyWith(_HeartRateHistory value, $Res Function(_HeartRateHistory) _then) = __$HeartRateHistoryCopyWithImpl;
@override @useResult
$Res call({
 List<List<HeartRateSpan>> runs, List<HeartRateGap> gaps
});




}
/// @nodoc
class __$HeartRateHistoryCopyWithImpl<$Res>
    implements _$HeartRateHistoryCopyWith<$Res> {
  __$HeartRateHistoryCopyWithImpl(this._self, this._then);

  final _HeartRateHistory _self;
  final $Res Function(_HeartRateHistory) _then;

/// Create a copy of HeartRateHistory
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? runs = null,Object? gaps = null,}) {
  return _then(_HeartRateHistory(
runs: null == runs ? _self._runs : runs // ignore: cast_nullable_to_non_nullable
as List<List<HeartRateSpan>>,gaps: null == gaps ? _self._gaps : gaps // ignore: cast_nullable_to_non_nullable
as List<HeartRateGap>,
  ));
}


}

// dart format on
