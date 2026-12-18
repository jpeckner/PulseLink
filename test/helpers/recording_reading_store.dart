// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'dart:async';

import 'package:pulselink/data/reading_recorder.dart';
import 'package:pulselink/data/reading_store.dart';
import 'package:pulselink/domain/stored_reading.dart';

import 'recording_tracker_service.dart';

/// A [ReadingStore] that records each change instead of storing it, and
/// answers each with [result]. Readings added while [result] is `done`
/// count as stored, and reach [watchNewestReading]'s listeners.
class RecordingReadingStore implements ReadingStore {
  /// Every reading added, stored or not.
  final readings = <StoredReading>[];
  final events = <ConnectionEvent>[];
  final deletedBefore = <DateTime>[];

  /// What every change returns. Changes are recorded whatever it is.
  ReadingStoreResult result = ReadingStoreResult.done;

  /// Whether [watchNewestReading] fails to start: it sends one failed
  /// result and ends, as DriftReadingStore's does when its first read fails.
  bool failToStartWatching = false;

  /// If set, unsubscribing from [watchNewestReading] or [addReadingResults]
  /// fails with it.
  Object? cancelFailure;

  /// Each listener to [addReadingResults], sent each result at once.
  final _resultListeners = <MultiStreamController<ReadingStoreResult>>[];

  /// A stream per listener, rather than a broadcast one, so a failing
  /// unsubscribe reaches it: a broadcast stream's cancel() doesn't return
  /// the onCancel future.
  @override
  Stream<ReadingStoreResult> get addReadingResults =>
      Stream.multi((controller) {
        _resultListeners.add(controller);
        controller.onCancel = () {
          _resultListeners.remove(controller);
          if (cancelFailure case final failure?) {
            return Future<void>.error(failure);
          }
        };
      });

  /// The readings added while [result] was `done`.
  final _stored = <StoredReading>[];

  /// Sends each watcher its result again, or a failed one.
  final _watchers = <void Function({required bool failed})>[];

  /// Sends every watcher its result again, as drift does after a change
  /// that doesn't touch the newest reading, such as deleting old ones.
  void resendToWatchers() {
    for (final watcher in [..._watchers]) {
      watcher(failed: false);
    }
  }

  /// Whether anything is watching the newest reading or the results.
  bool get hasListeners => _watchers.isNotEmpty || _resultListeners.isNotEmpty;

  /// Makes every watcher's query fail, as a database failing would.
  void failWatchers() {
    for (final watcher in [..._watchers]) {
      watcher(failed: true);
    }
  }

  /// Stores [reading] at once, as if from elsewhere: before a test's code
  /// starts, or from another source.
  void addStored(StoredReading reading) {
    _stored.add(reading);
    for (final watcher in [..._watchers]) {
      watcher(failed: false);
    }
  }

  @override
  Future<ReadingStoreResult> addReading(StoredReading reading) async {
    readings.add(reading);
    switch (result) {
      case ReadingStoreResult.done:
        addStored(reading);
      case ReadingStoreResult.storageFull || ReadingStoreResult.failed:
        break;
    }
    for (final listener in [..._resultListeners]) {
      listener.addSync(result);
    }
    return result;
  }

  @override
  Stream<ReadingStoreQuery<StoredReading>> watchNewestReading() =>
      Stream.multi((controller) {
        if (failToStartWatching) {
          controller
            ..add(const ReadingStoreQuery.failed())
            ..closeSync();
          return;
        }
        final floor = _stored.length;
        void send({required bool failed}) => controller.add(
          failed
              ? const ReadingStoreQuery.failed()
              : ReadingStoreQuery.loaded([
                  if (_stored.length > floor) _stored.last,
                ]),
        );
        send(failed: false);
        _watchers.add(send);
        controller.onCancel = () {
          _watchers.remove(send);
          if (cancelFailure case final failure?) {
            return Future<void>.error(failure);
          }
        };
      });

  @override
  Future<ReadingStoreResult> addConnectionEvent(ConnectionEvent event) async {
    events.add(event);
    return result;
  }

  @override
  Future<ReadingStoreResult> deleteBefore(DateTime cutoff) async {
    deletedBefore.add(cutoff);
    return result;
  }

  @override
  Future<ReadingStoreQuery<StoredReading>> readingsBetween({
    required DateTime from,
    required DateTime to,
  }) async => ReadingStoreQuery.loaded([
    for (final reading in _stored)
      if (!reading.sample.timestamp.isBefore(from) &&
          reading.sample.timestamp.isBefore(to))
        reading,
  ]);

  @override
  Future<ReadingStoreQuery<ConnectionEvent>> connectionEventsBetween({
    required DateTime from,
    required DateTime to,
  }) async => ReadingStoreQuery.loaded([
    for (final event in events)
      if (!event.occurredAt.isBefore(from) && event.occurredAt.isBefore(to))
        event,
  ]);
}

/// A recorder that stores in [store], noting how it goes to a
/// [RecordingTrackerService], for a SwitchableStrapDataSource under test.
ReadingRecorder recorderFor(RecordingReadingStore store) =>
    ReadingRecorder(store: store, tracker: RecordingTrackerService());
