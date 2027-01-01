// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:pulselink/data/reading_store.dart';
import 'package:pulselink/domain/heart_rate_history.dart';
import 'package:pulselink/domain/stored_reading.dart';

/// Debug and profile builds only. The disk space the debug override fakes.
enum DiskSpaceOverride {
  /// The real disk.
  none,

  /// Nearly out of space: [closeToFullBytes] free, though readings still
  /// save.
  closeToFull,

  /// Out of space: nothing can be stored.
  full,
}

/// Debug and profile builds only. The free space faked for
/// [DiskSpaceOverride.closeToFull]: under the 500 MB at which the phone is
/// nearly full.
const int closeToFullBytes = 100 * 1000 * 1000;

/// Debug and profile builds only. Wraps the [ReadingStore], and, while
/// `diskSpace` says the disk is full, answers every write as `storageFull`
/// without writing anything, so the save queue and the storage banner can
/// be tried by hand.
///
/// It sits above the real store, so faking a full disk never sets off making
/// room: no real readings are deleted. Reads and deletes pass through.
class DebugDiskSpaceStore implements ReadingStore {
  /// `diskSpace` says what to fake now, such as the debug override's
  /// setting.
  new(this._inner, {required this._diskSpace});

  final ReadingStore _inner;
  final DiskSpaceOverride Function() _diskSpace;

  /// The real store's results only: nothing follows faked failures, since
  /// they store nothing.
  @override
  Stream<ReadingStoreResult> get addResults => _inner.addResults;

  @override
  PendingWrite pendingReading(StoredReading reading) =>
      _inner.pendingReading(reading);

  @override
  PendingWrite pendingConnectionEvent(ConnectionEvent event) =>
      _inner.pendingConnectionEvent(event);

  @override
  Future<ReadingStoreResult> addAll(List<PendingWrite> writes) async =>
      switch (_diskSpace()) {
        DiskSpaceOverride.none ||
        DiskSpaceOverride.closeToFull => await _inner.addAll(writes),
        DiskSpaceOverride.full => ReadingStoreResult.storageFull,
      };

  @override
  Future<ReadingStoreResult> deleteBefore(DateTime cutoff) =>
      _inner.deleteBefore(cutoff);

  @override
  Future<ReadingStoreQuery<StoredReading>> readingsBetween({
    required DateTime from,
    required DateTime to,
  }) => _inner.readingsBetween(from: from, to: to);

  @override
  Future<ReadingStoreQuery<HeartRateSpan>> heartRateByMinute({
    required DateTime from,
    required DateTime to,
  }) => _inner.heartRateByMinute(from: from, to: to);

  @override
  Future<ReadingStoreQuery<DateTime>> lastHeartRateBefore(DateTime time) =>
      _inner.lastHeartRateBefore(time);

  @override
  Future<ReadingStoreQuery<DateTime>> firstHeartRateFrom(DateTime time) =>
      _inner.firstHeartRateFrom(time);

  @override
  Future<ReadingStoreQuery<ConnectionEvent>> connectionEventsBetween({
    required DateTime from,
    required DateTime to,
  }) => _inner.connectionEventsBetween(from: from, to: to);
}
