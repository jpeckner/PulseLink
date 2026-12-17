// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'live_heart_rate_state.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$LiveHeartRateState {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is LiveHeartRateState);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'LiveHeartRateState()';
}


}

/// @nodoc
class $LiveHeartRateStateCopyWith<$Res>  {
$LiveHeartRateStateCopyWith(LiveHeartRateState _, $Res Function(LiveHeartRateState) __);
}


/// Adds pattern-matching-related methods to [LiveHeartRateState].
extension LiveHeartRateStatePatterns on LiveHeartRateState {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( LiveHeartRateNoStrap value)?  noStrap,TResult Function( LiveHeartRateWaiting value)?  waiting,TResult Function( LiveHeartRateReading value)?  reading,TResult Function( LiveHeartRateConnectionFailed value)?  connectionFailed,required TResult orElse(),}){
final _that = this;
switch (_that) {
case LiveHeartRateNoStrap() when noStrap != null:
return noStrap(_that);case LiveHeartRateWaiting() when waiting != null:
return waiting(_that);case LiveHeartRateReading() when reading != null:
return reading(_that);case LiveHeartRateConnectionFailed() when connectionFailed != null:
return connectionFailed(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( LiveHeartRateNoStrap value)  noStrap,required TResult Function( LiveHeartRateWaiting value)  waiting,required TResult Function( LiveHeartRateReading value)  reading,required TResult Function( LiveHeartRateConnectionFailed value)  connectionFailed,}){
final _that = this;
switch (_that) {
case LiveHeartRateNoStrap():
return noStrap(_that);case LiveHeartRateWaiting():
return waiting(_that);case LiveHeartRateReading():
return reading(_that);case LiveHeartRateConnectionFailed():
return connectionFailed(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( LiveHeartRateNoStrap value)?  noStrap,TResult? Function( LiveHeartRateWaiting value)?  waiting,TResult? Function( LiveHeartRateReading value)?  reading,TResult? Function( LiveHeartRateConnectionFailed value)?  connectionFailed,}){
final _that = this;
switch (_that) {
case LiveHeartRateNoStrap() when noStrap != null:
return noStrap(_that);case LiveHeartRateWaiting() when waiting != null:
return waiting(_that);case LiveHeartRateReading() when reading != null:
return reading(_that);case LiveHeartRateConnectionFailed() when connectionFailed != null:
return connectionFailed(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function()?  noStrap,TResult Function()?  waiting,TResult Function( HeartRateSample sample,  bool isStale)?  reading,TResult Function( StrapConnectionFailure failure)?  connectionFailed,required TResult orElse(),}) {final _that = this;
switch (_that) {
case LiveHeartRateNoStrap() when noStrap != null:
return noStrap();case LiveHeartRateWaiting() when waiting != null:
return waiting();case LiveHeartRateReading() when reading != null:
return reading(_that.sample,_that.isStale);case LiveHeartRateConnectionFailed() when connectionFailed != null:
return connectionFailed(_that.failure);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function()  noStrap,required TResult Function()  waiting,required TResult Function( HeartRateSample sample,  bool isStale)  reading,required TResult Function( StrapConnectionFailure failure)  connectionFailed,}) {final _that = this;
switch (_that) {
case LiveHeartRateNoStrap():
return noStrap();case LiveHeartRateWaiting():
return waiting();case LiveHeartRateReading():
return reading(_that.sample,_that.isStale);case LiveHeartRateConnectionFailed():
return connectionFailed(_that.failure);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function()?  noStrap,TResult? Function()?  waiting,TResult? Function( HeartRateSample sample,  bool isStale)?  reading,TResult? Function( StrapConnectionFailure failure)?  connectionFailed,}) {final _that = this;
switch (_that) {
case LiveHeartRateNoStrap() when noStrap != null:
return noStrap();case LiveHeartRateWaiting() when waiting != null:
return waiting();case LiveHeartRateReading() when reading != null:
return reading(_that.sample,_that.isStale);case LiveHeartRateConnectionFailed() when connectionFailed != null:
return connectionFailed(_that.failure);case _:
  return null;

}
}

}

/// @nodoc


class LiveHeartRateNoStrap implements LiveHeartRateState {
  const LiveHeartRateNoStrap();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is LiveHeartRateNoStrap);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'LiveHeartRateState.noStrap()';
}


}




/// @nodoc


class LiveHeartRateWaiting implements LiveHeartRateState {
  const LiveHeartRateWaiting();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is LiveHeartRateWaiting);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'LiveHeartRateState.waiting()';
}


}




/// @nodoc


class LiveHeartRateReading implements LiveHeartRateState {
  const LiveHeartRateReading({required this.sample, required this.isStale});
  

 final  HeartRateSample sample;
 final  bool isStale;

/// Create a copy of LiveHeartRateState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LiveHeartRateReadingCopyWith<LiveHeartRateReading> get copyWith => _$LiveHeartRateReadingCopyWithImpl<LiveHeartRateReading>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is LiveHeartRateReading&&(identical(other.sample, sample) || other.sample == sample)&&(identical(other.isStale, isStale) || other.isStale == isStale));
}


@override
int get hashCode {
    return Object.hash(runtimeType,sample,isStale);
}

@override
String toString() {
    return 'LiveHeartRateState.reading(sample: $sample, isStale: $isStale)';
}


}

/// @nodoc
abstract mixin class $LiveHeartRateReadingCopyWith<$Res> implements $LiveHeartRateStateCopyWith<$Res> {
  factory $LiveHeartRateReadingCopyWith(LiveHeartRateReading value, $Res Function(LiveHeartRateReading) _then) = _$LiveHeartRateReadingCopyWithImpl;
@useResult
$Res call({
 HeartRateSample sample, bool isStale
});


$HeartRateSampleCopyWith<$Res> get sample;

}
/// @nodoc
class _$LiveHeartRateReadingCopyWithImpl<$Res>
    implements $LiveHeartRateReadingCopyWith<$Res> {
  _$LiveHeartRateReadingCopyWithImpl(this._self, this._then);

  final LiveHeartRateReading _self;
  final $Res Function(LiveHeartRateReading) _then;

/// Create a copy of LiveHeartRateState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? sample = null,Object? isStale = null,}) {
  return _then(LiveHeartRateReading(
sample: null == sample ? _self.sample : sample // ignore: cast_nullable_to_non_nullable
as HeartRateSample,isStale: null == isStale ? _self.isStale : isStale // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

/// Create a copy of LiveHeartRateState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$HeartRateSampleCopyWith<$Res> get sample {
  
  return $HeartRateSampleCopyWith<$Res>(_self.sample, (value) {
    return _then(_self.copyWith(sample: value));
  });
}
}

/// @nodoc


class LiveHeartRateConnectionFailed implements LiveHeartRateState {
  const LiveHeartRateConnectionFailed({required this.failure});
  

 final  StrapConnectionFailure failure;

/// Create a copy of LiveHeartRateState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LiveHeartRateConnectionFailedCopyWith<LiveHeartRateConnectionFailed> get copyWith => _$LiveHeartRateConnectionFailedCopyWithImpl<LiveHeartRateConnectionFailed>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is LiveHeartRateConnectionFailed&&(identical(other.failure, failure) || other.failure == failure));
}


@override
int get hashCode {
    return Object.hash(runtimeType,failure);
}

@override
String toString() {
    return 'LiveHeartRateState.connectionFailed(failure: $failure)';
}


}

/// @nodoc
abstract mixin class $LiveHeartRateConnectionFailedCopyWith<$Res> implements $LiveHeartRateStateCopyWith<$Res> {
  factory $LiveHeartRateConnectionFailedCopyWith(LiveHeartRateConnectionFailed value, $Res Function(LiveHeartRateConnectionFailed) _then) = _$LiveHeartRateConnectionFailedCopyWithImpl;
@useResult
$Res call({
 StrapConnectionFailure failure
});


$StrapConnectionFailureCopyWith<$Res> get failure;

}
/// @nodoc
class _$LiveHeartRateConnectionFailedCopyWithImpl<$Res>
    implements $LiveHeartRateConnectionFailedCopyWith<$Res> {
  _$LiveHeartRateConnectionFailedCopyWithImpl(this._self, this._then);

  final LiveHeartRateConnectionFailed _self;
  final $Res Function(LiveHeartRateConnectionFailed) _then;

/// Create a copy of LiveHeartRateState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? failure = null,}) {
  return _then(LiveHeartRateConnectionFailed(
failure: null == failure ? _self.failure : failure // ignore: cast_nullable_to_non_nullable
as StrapConnectionFailure,
  ));
}

/// Create a copy of LiveHeartRateState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$StrapConnectionFailureCopyWith<$Res> get failure {
  
  return $StrapConnectionFailureCopyWith<$Res>(_self.failure, (value) {
    return _then(_self.copyWith(failure: value));
  });
}
}

// dart format on
