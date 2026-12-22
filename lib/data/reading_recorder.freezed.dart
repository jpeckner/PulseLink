// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'reading_recorder.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$ReadingSaveStatus {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ReadingSaveStatus);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'ReadingSaveStatus()';
}


}

/// @nodoc
class $ReadingSaveStatusCopyWith<$Res>  {
$ReadingSaveStatusCopyWith(ReadingSaveStatus _, $Res Function(ReadingSaveStatus) __);
}


/// Adds pattern-matching-related methods to [ReadingSaveStatus].
extension ReadingSaveStatusPatterns on ReadingSaveStatus {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( ReadingSaveStatusIdle value)?  idle,TResult Function( ReadingSaveStatusSaving value)?  saving,TResult Function( ReadingSaveStatusBehind value)?  behind,required TResult orElse(),}){
final _that = this;
switch (_that) {
case ReadingSaveStatusIdle() when idle != null:
return idle(_that);case ReadingSaveStatusSaving() when saving != null:
return saving(_that);case ReadingSaveStatusBehind() when behind != null:
return behind(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( ReadingSaveStatusIdle value)  idle,required TResult Function( ReadingSaveStatusSaving value)  saving,required TResult Function( ReadingSaveStatusBehind value)  behind,}){
final _that = this;
switch (_that) {
case ReadingSaveStatusIdle():
return idle(_that);case ReadingSaveStatusSaving():
return saving(_that);case ReadingSaveStatusBehind():
return behind(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( ReadingSaveStatusIdle value)?  idle,TResult? Function( ReadingSaveStatusSaving value)?  saving,TResult? Function( ReadingSaveStatusBehind value)?  behind,}){
final _that = this;
switch (_that) {
case ReadingSaveStatusIdle() when idle != null:
return idle(_that);case ReadingSaveStatusSaving() when saving != null:
return saving(_that);case ReadingSaveStatusBehind() when behind != null:
return behind(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function()?  idle,TResult Function()?  saving,TResult Function( ReadingStorageProblem problem,  DateTime since,  bool droppedSome)?  behind,required TResult orElse(),}) {final _that = this;
switch (_that) {
case ReadingSaveStatusIdle() when idle != null:
return idle();case ReadingSaveStatusSaving() when saving != null:
return saving();case ReadingSaveStatusBehind() when behind != null:
return behind(_that.problem,_that.since,_that.droppedSome);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function()  idle,required TResult Function()  saving,required TResult Function( ReadingStorageProblem problem,  DateTime since,  bool droppedSome)  behind,}) {final _that = this;
switch (_that) {
case ReadingSaveStatusIdle():
return idle();case ReadingSaveStatusSaving():
return saving();case ReadingSaveStatusBehind():
return behind(_that.problem,_that.since,_that.droppedSome);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function()?  idle,TResult? Function()?  saving,TResult? Function( ReadingStorageProblem problem,  DateTime since,  bool droppedSome)?  behind,}) {final _that = this;
switch (_that) {
case ReadingSaveStatusIdle() when idle != null:
return idle();case ReadingSaveStatusSaving() when saving != null:
return saving();case ReadingSaveStatusBehind() when behind != null:
return behind(_that.problem,_that.since,_that.droppedSome);case _:
  return null;

}
}

}

/// @nodoc


class ReadingSaveStatusIdle implements ReadingSaveStatus {
  const ReadingSaveStatusIdle();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ReadingSaveStatusIdle);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'ReadingSaveStatus.idle()';
}


}




/// @nodoc


class ReadingSaveStatusSaving implements ReadingSaveStatus {
  const ReadingSaveStatusSaving();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ReadingSaveStatusSaving);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'ReadingSaveStatus.saving()';
}


}




/// @nodoc


class ReadingSaveStatusBehind implements ReadingSaveStatus {
  const ReadingSaveStatusBehind({required this.problem, required this.since, required this.droppedSome});
  

 final  ReadingStorageProblem problem;
 final  DateTime since;
 final  bool droppedSome;

/// Create a copy of ReadingSaveStatus
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ReadingSaveStatusBehindCopyWith<ReadingSaveStatusBehind> get copyWith => _$ReadingSaveStatusBehindCopyWithImpl<ReadingSaveStatusBehind>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ReadingSaveStatusBehind&&(identical(other.problem, problem) || other.problem == problem)&&(identical(other.since, since) || other.since == since)&&(identical(other.droppedSome, droppedSome) || other.droppedSome == droppedSome));
}


@override
int get hashCode {
    return Object.hash(runtimeType,problem,since,droppedSome);
}

@override
String toString() {
    return 'ReadingSaveStatus.behind(problem: $problem, since: $since, droppedSome: $droppedSome)';
}


}

/// @nodoc
abstract mixin class $ReadingSaveStatusBehindCopyWith<$Res> implements $ReadingSaveStatusCopyWith<$Res> {
  factory $ReadingSaveStatusBehindCopyWith(ReadingSaveStatusBehind value, $Res Function(ReadingSaveStatusBehind) _then) = _$ReadingSaveStatusBehindCopyWithImpl;
@useResult
$Res call({
 ReadingStorageProblem problem, DateTime since, bool droppedSome
});




}
/// @nodoc
class _$ReadingSaveStatusBehindCopyWithImpl<$Res>
    implements $ReadingSaveStatusBehindCopyWith<$Res> {
  _$ReadingSaveStatusBehindCopyWithImpl(this._self, this._then);

  final ReadingSaveStatusBehind _self;
  final $Res Function(ReadingSaveStatusBehind) _then;

/// Create a copy of ReadingSaveStatus
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? problem = null,Object? since = null,Object? droppedSome = null,}) {
  return _then(ReadingSaveStatusBehind(
problem: null == problem ? _self.problem : problem // ignore: cast_nullable_to_non_nullable
as ReadingStorageProblem,since: null == since ? _self.since : since // ignore: cast_nullable_to_non_nullable
as DateTime,droppedSome: null == droppedSome ? _self.droppedSome : droppedSome // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

// dart format on
