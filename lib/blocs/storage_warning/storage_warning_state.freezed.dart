// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'storage_warning_state.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$StorageWarningState {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is StorageWarningState);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'StorageWarningState()';
}


}

/// @nodoc
class $StorageWarningStateCopyWith<$Res>  {
$StorageWarningStateCopyWith(StorageWarningState _, $Res Function(StorageWarningState) __);
}


/// Adds pattern-matching-related methods to [StorageWarningState].
extension StorageWarningStatePatterns on StorageWarningState {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( StorageWarningNone value)?  none,TResult Function( StorageWarningNearlyFull value)?  nearlyFull,TResult Function( StorageWarningNotSaving value)?  notSaving,required TResult orElse(),}){
final _that = this;
switch (_that) {
case StorageWarningNone() when none != null:
return none(_that);case StorageWarningNearlyFull() when nearlyFull != null:
return nearlyFull(_that);case StorageWarningNotSaving() when notSaving != null:
return notSaving(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( StorageWarningNone value)  none,required TResult Function( StorageWarningNearlyFull value)  nearlyFull,required TResult Function( StorageWarningNotSaving value)  notSaving,}){
final _that = this;
switch (_that) {
case StorageWarningNone():
return none(_that);case StorageWarningNearlyFull():
return nearlyFull(_that);case StorageWarningNotSaving():
return notSaving(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( StorageWarningNone value)?  none,TResult? Function( StorageWarningNearlyFull value)?  nearlyFull,TResult? Function( StorageWarningNotSaving value)?  notSaving,}){
final _that = this;
switch (_that) {
case StorageWarningNone() when none != null:
return none(_that);case StorageWarningNearlyFull() when nearlyFull != null:
return nearlyFull(_that);case StorageWarningNotSaving() when notSaving != null:
return notSaving(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function()?  none,TResult Function()?  nearlyFull,TResult Function( ReadingStorageProblem problem,  DateTime since,  UnsavedLimit limit)?  notSaving,required TResult orElse(),}) {final _that = this;
switch (_that) {
case StorageWarningNone() when none != null:
return none();case StorageWarningNearlyFull() when nearlyFull != null:
return nearlyFull();case StorageWarningNotSaving() when notSaving != null:
return notSaving(_that.problem,_that.since,_that.limit);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function()  none,required TResult Function()  nearlyFull,required TResult Function( ReadingStorageProblem problem,  DateTime since,  UnsavedLimit limit)  notSaving,}) {final _that = this;
switch (_that) {
case StorageWarningNone():
return none();case StorageWarningNearlyFull():
return nearlyFull();case StorageWarningNotSaving():
return notSaving(_that.problem,_that.since,_that.limit);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function()?  none,TResult? Function()?  nearlyFull,TResult? Function( ReadingStorageProblem problem,  DateTime since,  UnsavedLimit limit)?  notSaving,}) {final _that = this;
switch (_that) {
case StorageWarningNone() when none != null:
return none();case StorageWarningNearlyFull() when nearlyFull != null:
return nearlyFull();case StorageWarningNotSaving() when notSaving != null:
return notSaving(_that.problem,_that.since,_that.limit);case _:
  return null;

}
}

}

/// @nodoc


class StorageWarningNone implements StorageWarningState {
  const StorageWarningNone();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is StorageWarningNone);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'StorageWarningState.none()';
}


}




/// @nodoc


class StorageWarningNearlyFull implements StorageWarningState {
  const StorageWarningNearlyFull();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is StorageWarningNearlyFull);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'StorageWarningState.nearlyFull()';
}


}




/// @nodoc


class StorageWarningNotSaving implements StorageWarningState {
  const StorageWarningNotSaving({required this.problem, required this.since, required this.limit});
  

 final  ReadingStorageProblem problem;
 final  DateTime since;
 final  UnsavedLimit limit;

/// Create a copy of StorageWarningState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$StorageWarningNotSavingCopyWith<StorageWarningNotSaving> get copyWith => _$StorageWarningNotSavingCopyWithImpl<StorageWarningNotSaving>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is StorageWarningNotSaving&&(identical(other.problem, problem) || other.problem == problem)&&(identical(other.since, since) || other.since == since)&&(identical(other.limit, limit) || other.limit == limit));
}


@override
int get hashCode {
    return Object.hash(runtimeType,problem,since,limit);
}

@override
String toString() {
    return 'StorageWarningState.notSaving(problem: $problem, since: $since, limit: $limit)';
}


}

/// @nodoc
abstract mixin class $StorageWarningNotSavingCopyWith<$Res> implements $StorageWarningStateCopyWith<$Res> {
  factory $StorageWarningNotSavingCopyWith(StorageWarningNotSaving value, $Res Function(StorageWarningNotSaving) _then) = _$StorageWarningNotSavingCopyWithImpl;
@useResult
$Res call({
 ReadingStorageProblem problem, DateTime since, UnsavedLimit limit
});




}
/// @nodoc
class _$StorageWarningNotSavingCopyWithImpl<$Res>
    implements $StorageWarningNotSavingCopyWith<$Res> {
  _$StorageWarningNotSavingCopyWithImpl(this._self, this._then);

  final StorageWarningNotSaving _self;
  final $Res Function(StorageWarningNotSaving) _then;

/// Create a copy of StorageWarningState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? problem = null,Object? since = null,Object? limit = null,}) {
  return _then(StorageWarningNotSaving(
problem: null == problem ? _self.problem : problem // ignore: cast_nullable_to_non_nullable
as ReadingStorageProblem,since: null == since ? _self.since : since // ignore: cast_nullable_to_non_nullable
as DateTime,limit: null == limit ? _self.limit : limit // ignore: cast_nullable_to_non_nullable
as UnsavedLimit,
  ));
}


}

// dart format on
