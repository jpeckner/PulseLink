// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'stored_reading.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$StoredReading {

/// The sample. Read back from storage, its timestamp is in UTC.
 HeartRateSample get sample;
/// Create a copy of StoredReading
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$StoredReadingCopyWith<StoredReading> get copyWith => _$StoredReadingCopyWithImpl<StoredReading>(this as StoredReading, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as StoredReading;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is StoredReading&&(identical(other.sample, _this.sample) || other.sample == _this.sample));
}


@override
int get hashCode {
  final _this = this as StoredReading;
  return Object.hash(runtimeType,_this.sample);
}

@override
String toString() {
  final _this = this as StoredReading;
  return 'StoredReading(sample: ${_this.sample})';
}


}

/// @nodoc
abstract mixin class $StoredReadingCopyWith<$Res>  {
  factory $StoredReadingCopyWith(StoredReading value, $Res Function(StoredReading) _then) = _$StoredReadingCopyWithImpl;
@useResult
$Res call({
 HeartRateSample sample
});


$HeartRateSampleCopyWith<$Res> get sample;

}
/// @nodoc
class _$StoredReadingCopyWithImpl<$Res>
    implements $StoredReadingCopyWith<$Res> {
  _$StoredReadingCopyWithImpl(this._self, this._then);

  final StoredReading _self;
  final $Res Function(StoredReading) _then;

/// Create a copy of StoredReading
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? sample = null,}) {
  return _then(StoredReading(
sample: null == sample ? _self.sample : sample // ignore: cast_nullable_to_non_nullable
as HeartRateSample,
  ));
}
/// Create a copy of StoredReading
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$HeartRateSampleCopyWith<$Res> get sample {
  
  return $HeartRateSampleCopyWith<$Res>(_self.sample, (value) {
    return _then(_self.copyWith(sample: value));
  });
}
}


/// Adds pattern-matching-related methods to [StoredReading].
extension StoredReadingPatterns on StoredReading {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _StoredReading value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _StoredReading() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _StoredReading value)  $default,){
final _that = this;
switch (_that) {
case _StoredReading():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _StoredReading value)?  $default,){
final _that = this;
switch (_that) {
case _StoredReading() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( HeartRateSample sample)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _StoredReading() when $default != null:
return $default(_that.sample);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( HeartRateSample sample)  $default,) {final _that = this;
switch (_that) {
case _StoredReading():
return $default(_that.sample);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( HeartRateSample sample)?  $default,) {final _that = this;
switch (_that) {
case _StoredReading() when $default != null:
return $default(_that.sample);case _:
  return null;

}
}

}

/// @nodoc


class _StoredReading implements StoredReading {
  const _StoredReading({required this.sample});
  

/// The sample. Read back from storage, its timestamp is in UTC.
@override final  HeartRateSample sample;

/// Create a copy of StoredReading
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$StoredReadingCopyWith<_StoredReading> get copyWith => __$StoredReadingCopyWithImpl<_StoredReading>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _StoredReading&&(identical(other.sample, sample) || other.sample == sample));
}


@override
int get hashCode {
    return Object.hash(runtimeType,sample);
}

@override
String toString() {
    return 'StoredReading(sample: $sample)';
}


}

/// @nodoc
abstract mixin class _$StoredReadingCopyWith<$Res> implements $StoredReadingCopyWith<$Res> {
  factory _$StoredReadingCopyWith(_StoredReading value, $Res Function(_StoredReading) _then) = __$StoredReadingCopyWithImpl;
@override @useResult
$Res call({
 HeartRateSample sample
});


@override $HeartRateSampleCopyWith<$Res> get sample;

}
/// @nodoc
class __$StoredReadingCopyWithImpl<$Res>
    implements _$StoredReadingCopyWith<$Res> {
  __$StoredReadingCopyWithImpl(this._self, this._then);

  final _StoredReading _self;
  final $Res Function(_StoredReading) _then;

/// Create a copy of StoredReading
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? sample = null,}) {
  return _then(_StoredReading(
sample: null == sample ? _self.sample : sample // ignore: cast_nullable_to_non_nullable
as HeartRateSample,
  ));
}

/// Create a copy of StoredReading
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
mixin _$ConnectionEvent {

/// When it happened. Read back from storage, it's in UTC.
 DateTime get occurredAt; ConnectionEventKind get kind;
/// Create a copy of ConnectionEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ConnectionEventCopyWith<ConnectionEvent> get copyWith => _$ConnectionEventCopyWithImpl<ConnectionEvent>(this as ConnectionEvent, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as ConnectionEvent;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ConnectionEvent&&(identical(other.occurredAt, _this.occurredAt) || other.occurredAt == _this.occurredAt)&&(identical(other.kind, _this.kind) || other.kind == _this.kind));
}


@override
int get hashCode {
  final _this = this as ConnectionEvent;
  return Object.hash(runtimeType,_this.occurredAt,_this.kind);
}

@override
String toString() {
  final _this = this as ConnectionEvent;
  return 'ConnectionEvent(occurredAt: ${_this.occurredAt}, kind: ${_this.kind})';
}


}

/// @nodoc
abstract mixin class $ConnectionEventCopyWith<$Res>  {
  factory $ConnectionEventCopyWith(ConnectionEvent value, $Res Function(ConnectionEvent) _then) = _$ConnectionEventCopyWithImpl;
@useResult
$Res call({
 DateTime occurredAt, ConnectionEventKind kind
});




}
/// @nodoc
class _$ConnectionEventCopyWithImpl<$Res>
    implements $ConnectionEventCopyWith<$Res> {
  _$ConnectionEventCopyWithImpl(this._self, this._then);

  final ConnectionEvent _self;
  final $Res Function(ConnectionEvent) _then;

/// Create a copy of ConnectionEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? occurredAt = null,Object? kind = null,}) {
  return _then(ConnectionEvent(
occurredAt: null == occurredAt ? _self.occurredAt : occurredAt // ignore: cast_nullable_to_non_nullable
as DateTime,kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as ConnectionEventKind,
  ));
}

}


/// Adds pattern-matching-related methods to [ConnectionEvent].
extension ConnectionEventPatterns on ConnectionEvent {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ConnectionEvent value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ConnectionEvent() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ConnectionEvent value)  $default,){
final _that = this;
switch (_that) {
case _ConnectionEvent():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ConnectionEvent value)?  $default,){
final _that = this;
switch (_that) {
case _ConnectionEvent() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( DateTime occurredAt,  ConnectionEventKind kind)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ConnectionEvent() when $default != null:
return $default(_that.occurredAt,_that.kind);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( DateTime occurredAt,  ConnectionEventKind kind)  $default,) {final _that = this;
switch (_that) {
case _ConnectionEvent():
return $default(_that.occurredAt,_that.kind);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( DateTime occurredAt,  ConnectionEventKind kind)?  $default,) {final _that = this;
switch (_that) {
case _ConnectionEvent() when $default != null:
return $default(_that.occurredAt,_that.kind);case _:
  return null;

}
}

}

/// @nodoc


class _ConnectionEvent implements ConnectionEvent {
  const _ConnectionEvent({required this.occurredAt, required this.kind});
  

/// When it happened. Read back from storage, it's in UTC.
@override final  DateTime occurredAt;
@override final  ConnectionEventKind kind;

/// Create a copy of ConnectionEvent
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ConnectionEventCopyWith<_ConnectionEvent> get copyWith => __$ConnectionEventCopyWithImpl<_ConnectionEvent>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ConnectionEvent&&(identical(other.occurredAt, occurredAt) || other.occurredAt == occurredAt)&&(identical(other.kind, kind) || other.kind == kind));
}


@override
int get hashCode {
    return Object.hash(runtimeType,occurredAt,kind);
}

@override
String toString() {
    return 'ConnectionEvent(occurredAt: $occurredAt, kind: $kind)';
}


}

/// @nodoc
abstract mixin class _$ConnectionEventCopyWith<$Res> implements $ConnectionEventCopyWith<$Res> {
  factory _$ConnectionEventCopyWith(_ConnectionEvent value, $Res Function(_ConnectionEvent) _then) = __$ConnectionEventCopyWithImpl;
@override @useResult
$Res call({
 DateTime occurredAt, ConnectionEventKind kind
});




}
/// @nodoc
class __$ConnectionEventCopyWithImpl<$Res>
    implements _$ConnectionEventCopyWith<$Res> {
  __$ConnectionEventCopyWithImpl(this._self, this._then);

  final _ConnectionEvent _self;
  final $Res Function(_ConnectionEvent) _then;

/// Create a copy of ConnectionEvent
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? occurredAt = null,Object? kind = null,}) {
  return _then(_ConnectionEvent(
occurredAt: null == occurredAt ? _self.occurredAt : occurredAt // ignore: cast_nullable_to_non_nullable
as DateTime,kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as ConnectionEventKind,
  ));
}


}

// dart format on
