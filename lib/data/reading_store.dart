// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:freezed_annotation/freezed_annotation.dart';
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

/// Every heart-rate reading and connection event, kept on the device.
///
/// Expected failures, such as the device being out of storage, come back as
/// typed results; none of its methods throws for them.
abstract interface class ReadingStore {
  /// Stores [reading], with its RR intervals. If the device is out of
  /// storage, first deletes a batch of the oldest readings to make room. If
  /// [reading] still doesn't fit, it deletes no more until one is stored, so
  /// a full device can't cost the whole history.
  Future<ReadingStoreResult> addReading(StoredReading reading);

  /// The reading stored most recently since this was called, now and after
  /// every change: loaded with that one reading, loaded with none before
  /// one is stored, or failed. This is what the app shows: a reading
  /// appears only once it's stored. Never carries errors.
  ///
  /// It goes by the order readings were stored, not their timestamps, so a
  /// clock set back can't hide new ones.
  Stream<ReadingStoreQuery<StoredReading>> watchNewestReading();

  /// The result of each [addReading], as it finishes, whoever called it.
  /// [watchNewestReading] shows what was stored; this shows when storing
  /// fails, so the app can say so rather than show a reading that isn't
  /// kept. A broadcast stream, open as long as the store; never carries
  /// errors.
  Stream<ReadingStoreResult> get addReadingResults;

  /// Stores [event].
  Future<ReadingStoreResult> addConnectionEvent(ConnectionEvent event);

  /// The readings measured from [from] up to but not including [to], oldest
  /// first.
  Future<ReadingStoreQuery<StoredReading>> readingsBetween({
    required DateTime from,
    required DateTime to,
  });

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
