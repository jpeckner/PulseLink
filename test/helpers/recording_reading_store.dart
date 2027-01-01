// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'dart:async';

import 'package:pulselink/data/reading_recorder.dart';
import 'package:pulselink/data/reading_store.dart';
import 'package:pulselink/domain/heart_rate_history.dart';
import 'package:pulselink/domain/heart_rate_sample.dart';
import 'package:pulselink/domain/stored_reading.dart';

import 'recording_tracker_service.dart';

/// A [ReadingStore] in memory that records what it's asked to do, and
/// answers as a test sets it to.
class RecordingReadingStore implements ReadingStore {
  /// The readings stored, in order: those in calls answered `done`.
  final readings = <StoredReading>[];

  /// The connection events stored, as for [readings].
  final events = <ConnectionEvent>[];

  /// What [heartRateByMinute] returns, for the range asked for. Not worked
  /// out from [readings]: a test sets it.
  final minutes = <HeartRateSpan>[];

  final deletedBefore = <DateTime>[];

  /// The writes passed to each [addAll], stored or not.
  final batches = <List<PendingWrite>>[];

  /// What every change returns, once [nextResults] is used up. Changes are
  /// recorded whatever it is.
  ReadingStoreResult result = ReadingStoreResult.done;

  /// What the next calls to [addAll] return, in order, before [result].
  final nextResults = <ReadingStoreResult>[];

  /// If set, [addAll] waits for it before answering, so a test can check
  /// what happens while one is running.
  Completer<void>? gate;

  /// How many calls to [addAll] are running now, and the most at once.
  int inFlight = 0;
  int mostInFlight = 0;

  /// Whether every query answers `failed`.
  bool failsQueries = false;

  /// Whether queries for connection events answer `failed`, even if
  /// [failsQueries] is false.
  bool failsEventQueries = false;

  /// Whether [lastHeartRateBefore] and [firstHeartRateFrom] answer `failed`,
  /// even if [failsQueries] is false.
  bool failsEdgeQueries = false;

  /// If set, each query waits for it before answering.
  Completer<void>? queryGate;

  /// The range each query for heart rates asked for, in order.
  final queries = <({DateTime from, DateTime to})>[];

  /// If set, unsubscribing from [addResults] fails with it.
  Object? cancelFailure;

  /// Each listener to [addResults], sent each result at once.
  final _resultListeners = <MultiStreamController<ReadingStoreResult>>[];

  /// A stream per listener, rather than a broadcast one, so a failing
  /// unsubscribe reaches it: a broadcast stream's cancel() doesn't return
  /// the onCancel future.
  @override
  Stream<ReadingStoreResult> get addResults => Stream.multi((controller) {
    _resultListeners.add(controller);
    controller.onCancel = () {
      _resultListeners.remove(controller);
      if (cancelFailure case final failure?) {
        return Future<void>.error(failure);
      }
    };
  });

  /// Whether anything is listening to the results.
  bool get hasListeners => _resultListeners.isNotEmpty;

  @override
  PendingWrite pendingReading(StoredReading reading) => PendingReading(reading);

  @override
  PendingWrite pendingConnectionEvent(ConnectionEvent event) =>
      PendingConnectionEvent(event);

  @override
  Future<ReadingStoreResult> addAll(List<PendingWrite> writes) async {
    batches.add(writes);
    inFlight++;
    if (inFlight > mostInFlight) {
      mostInFlight = inFlight;
    }
    try {
      await gate?.future;
    } finally {
      inFlight--;
    }
    final answer = nextResults.isEmpty ? result : nextResults.removeAt(0);
    switch (answer) {
      case ReadingStoreResult.done:
        for (final write in writes) {
          switch (write) {
            case PendingReading(:final reading):
              readings.add(reading);
            case PendingConnectionEvent(:final event):
              events.add(event);
          }
        }
      case ReadingStoreResult.storageFull || ReadingStoreResult.failed:
        break;
    }
    for (final listener in [..._resultListeners]) {
      listener.addSync(answer);
    }
    return answer;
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
  }) {
    queries.add((from: from, to: to));
    return _answer(
      () => readings.where((reading) {
        final timestamp = reading.sample.timestamp;
        return !timestamp.isBefore(from) && timestamp.isBefore(to);
      }).toList(),
    );
  }

  Future<ReadingStoreQuery<T>> _answer<T>(
    List<T> Function() items, {
    bool fails = false,
  }) async {
    await queryGate?.future;
    return failsQueries || fails ? const .failed() : .loaded(items());
  }

  @override
  Future<ReadingStoreQuery<HeartRateSpan>> heartRateByMinute({
    required DateTime from,
    required DateTime to,
  }) {
    queries.add((from: from, to: to));
    return _answer(
      () => minutes.where((minute) {
        return !minute.firstAt.isBefore(from) && minute.firstAt.isBefore(to);
      }).toList(),
    );
  }

  @override
  Future<ReadingStoreQuery<DateTime>> lastHeartRateBefore(DateTime time) =>
      _answer(
        () => [?_heartRateTimes.where((at) => at.isBefore(time)).lastOrNull],
        fails: failsEdgeQueries,
      );

  @override
  Future<ReadingStoreQuery<DateTime>> firstHeartRateFrom(DateTime time) =>
      _answer(
        () => [?_heartRateTimes.where((at) => !at.isBefore(time)).firstOrNull],
        fails: failsEdgeQueries,
      );

  /// When each of [readings] with a heart rate was measured, in order.
  Iterable<DateTime> get _heartRateTimes => readings
      .map((reading) => reading.sample)
      .whereType<MeasuredHeartRateSample>()
      .map((sample) => sample.timestamp);

  @override
  Future<ReadingStoreQuery<ConnectionEvent>> connectionEventsBetween({
    required DateTime from,
    required DateTime to,
  }) => _answer(
    () => events.where((event) {
      return !event.occurredAt.isBefore(from) && event.occurredAt.isBefore(to);
    }).toList(),
    fails: failsEventQueries,
  );
}

/// Stores one reading or connection event at a time, as tests of a store
/// often do.
extension StoreOne on ReadingStore {
  Future<ReadingStoreResult> addReading(StoredReading reading) =>
      addAll([pendingReading(reading)]);

  Future<ReadingStoreResult> addConnectionEvent(ConnectionEvent event) =>
      addAll([pendingConnectionEvent(event)]);
}

ReadingRecorder recorderFor(RecordingReadingStore store) =>
    ReadingRecorder(store: store, tracker: RecordingTrackerService());
