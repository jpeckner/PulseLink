// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:pulselink/domain/heart_rate_history.dart';
import 'package:pulselink/domain/stored_reading.dart';

part 'reading_store.freezed.dart';

/// How a change to a [ReadingStore] went.
enum ReadingStoreResult {
  /// The change was made.
  done,

  /// The device has no room left, so nothing was changed. An expected
  /// failure, which the user can fix by freeing space. When adding a
  /// reading, the store has already tried to make room, by deleting some of
  /// the oldest ones.
  storageFull,

  /// Nothing was changed, for a reason that shouldn't happen, such as the
  /// database not opening. The store has already reported it.
  failed,
}

/// Checks on a [ReadingStoreResult].
extension ReadingStoreResultChecks on ReadingStoreResult {
  /// Whether the device had no room left. A switch rather than `==`, so a
  /// new case must say whether it counts.
  bool get isStorageFull => switch (this) {
    ReadingStoreResult.storageFull => true,
    ReadingStoreResult.done || ReadingStoreResult.failed => false,
  };
}

/// How reading from a [ReadingStore] went.
@freezed
sealed class ReadingStoreQuery<T> with _$ReadingStoreQuery<T> {
  /// What was stored. Anything stored that isn't valid is left out, and the
  /// store reports it.
  const factory loaded(List<T> items) = ReadingStoreLoaded<T>;

  /// Nothing could be read, for a reason that shouldn't happen. The store
  /// has already reported it.
  const factory failed() = ReadingStoreQueryFailed<T>;
}

/// A reading or connection event waiting to be stored, made by
/// [ReadingStore.pendingReading] or [ReadingStore.pendingConnectionEvent]
/// as it arrives, then stored with [ReadingStore.addAll], perhaps much later.
sealed class PendingWrite;

/// A reading waiting to be stored.
final class PendingReading extends PendingWrite {
  /// Use [ReadingStore.pendingReading], which notes what the store needs to
  /// know about the moment it arrived.
  new(this.reading);

  final StoredReading reading;
}

/// A connection event waiting to be stored.
final class PendingConnectionEvent extends PendingWrite {
  /// Use [ReadingStore.pendingConnectionEvent], as for a reading.
  new(this.event);

  final ConnectionEvent event;
}

/// Every heart-rate reading and connection event, kept on the device.
///
/// Expected failures, such as the device being out of storage, come back as
/// typed results; none of its methods throws for them.
abstract interface class ReadingStore {
  /// [reading], ready to store with [addAll]. Called as it arrives: the
  /// store notes then anything it needs to know about that moment, such as
  /// whether it's demo data in a debug build, since storing can wait until
  /// long after.
  PendingWrite pendingReading(StoredReading reading);

  /// As [pendingReading], for a connection event.
  PendingWrite pendingConnectionEvent(ConnectionEvent event);

  /// Stores [writes], readings with their RR intervals, in order, all or
  /// none. If the device is out of storage, first deletes a batch of the
  /// oldest readings to make room. If they still don't fit, it deletes no
  /// more until something is stored, so a full device can't cost the whole
  /// history.
  Future<ReadingStoreResult> addAll(List<PendingWrite> writes);

  /// The result of each [addAll], as it finishes, whoever called it, such as
  /// for deleting old readings as new ones are stored. A broadcast stream,
  /// open as long as the store; never carries errors.
  Stream<ReadingStoreResult> get addResults;

  /// The readings measured from [from] up to but not including [to], oldest
  /// first.
  Future<ReadingStoreQuery<StoredReading>> readingsBetween({
    required DateTime from,
    required DateTime to,
  });

  /// The heart rate measured from [from] up to but not including [to], a
  /// minute at a time, oldest first, for ranges too long to load every
  /// reading of.
  ///
  /// Each span covers one clock minute, or part of one: a gap (more than
  /// [readingGapThreshold] with no heart rate) splits the minute it's in, so
  /// no span has a gap inside it. A minute with no heart rate has no span.
  Future<ReadingStoreQuery<HeartRateSpan>> heartRateByMinute({
    required DateTime from,
    required DateTime to,
  });

  /// When the last heart rate before [time] was measured, or nothing if none
  /// was. With [firstHeartRateFrom], shows a gap that crosses the edge of a
  /// range.
  Future<ReadingStoreQuery<DateTime>> lastHeartRateBefore(DateTime time);

  /// When the first heart rate at [time] or after was measured, or nothing
  /// if none was.
  Future<ReadingStoreQuery<DateTime>> firstHeartRateFrom(DateTime time);

  /// The connection events from [from] up to but not including [to], oldest
  /// first.
  Future<ReadingStoreQuery<ConnectionEvent>> connectionEventsBetween({
    required DateTime from,
    required DateTime to,
  });

  /// Deletes the readings measured, and the connection events that
  /// happened, before [cutoff].
  Future<ReadingStoreResult> deleteBefore(DateTime cutoff);
}
