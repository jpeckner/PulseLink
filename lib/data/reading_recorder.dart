// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'dart:async';
import 'dart:math';

import 'package:clock/clock.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:pulselink/data/reading_store.dart';
import 'package:pulselink/data/tracker_service.dart';
import 'package:pulselink/data/unsaved_queue.dart';
import 'package:pulselink/domain/heart_rate_sample.dart';
import 'package:pulselink/domain/stored_reading.dart';

part 'reading_recorder.freezed.dart';

/// Whether [ReadingRecorder] is keeping up with what arrives.
@freezed
sealed class ReadingSaveStatus with _$ReadingSaveStatus {
  /// Everything that's arrived is stored.
  const factory idle() = ReadingSaveStatusIdle;

  /// Storing what's arrived now, and the last save didn't fail.
  const factory saving() = ReadingSaveStatusSaving;

  /// Storing failed, for the reason in [problem], so what arrived since
  /// [since], by the clock, is kept in memory until it can be stored. It's
  /// lost if the app stops first. Trying again is still this, not saving,
  /// until a batch is stored. [limit] says how close that is to the most it
  /// keeps; once it's reached, the oldest are dropped, so some since [since]
  /// are gone.
  ///
  /// [since] stays the same until storing works again, so it doesn't change
  /// with each reading.
  const factory behind({
    required ReadingStorageProblem problem,
    required DateTime since,
    required UnsavedLimit limit,
  }) = ReadingSaveStatusBehind;
}

/// How much [ReadingRecorder] stores and keeps at once, and how long it waits
/// to try again.
class ReadingRecorderParams {
  /// The defaults are what the app uses.
  const new({
    this.batchSize = 100,
    this.maxUnsaved = 14400,
    this.minRetryGap = const Duration(seconds: 5),
    this.maxRetryGap = const Duration(minutes: 1),
  });

  /// The most stored at once.
  final int batchSize;

  /// The most readings and connection events kept in memory while they
  /// can't be stored: about four hours of readings, at one a second, which
  /// is a few megabytes.
  final int maxUnsaved;

  /// The shortest wait after a failure before trying again.
  final Duration minRetryGap;

  /// The longest wait between tries while storing keeps failing.
  final Duration maxRetryGap;
}

/// Stores each sample, and when samples start and stop arriving.
/// `SwitchableStrapDataSource` hands it every sample from the current
/// source. Nothing waits for it: the app shows samples as they arrive, and
/// [statuses] says when they aren't being stored.
///
/// Everything waits in memory, in order, until it's stored. One save runs at
/// a time, storing a batch at once, so a backlog clears quickly. When storing
/// fails, it waits before trying again: the shortest wait at first, doubling
/// to at most the longest, and never less than the shortest after a failure,
/// whatever asks for it. New samples don't ask while it's behind, so a broken
/// store isn't tried once a second. Only so many wait: past that, the oldest
/// are dropped. [ReadingRecorderParams] sets each of these.
///
/// It never says where a sample came from: in debug and profile builds, the
/// store notes demo data as each is handed over.
class ReadingRecorder {
  /// Each change in how storing goes is noted to `tracker`.
  new({
    required this._store,
    required this._tracker,
    this.params = const ReadingRecorderParams(),
  }) : _unsaved = UnsavedQueue(
         batchSize: params.batchSize,
         maxUnsaved: params.maxUnsaved,
       );

  /// How much is stored and kept at once, and how long it waits to try
  /// again.
  final ReadingRecorderParams params;

  final ReadingStore _store;
  final TrackerService _tracker;

  /// Whether samples are arriving now.
  bool _isReceiving = false;

  /// What's waiting to be stored, or being stored now.
  final UnsavedQueue _unsaved;

  /// Where the saving is up to. Set only by [_moveTo] and [close].
  _SaveState _state = const _Idle();

  /// The last status sent to [statuses]. Set only by [_publish], which
  /// works it out from [_state] and [_unsaved].
  ReadingSaveStatus _status = const ReadingSaveStatus.idle();
  final _statuses = StreamController<ReadingSaveStatus>.broadcast();

  /// The last result noted, so a result is noted only when it changes
  /// rather than once a second.
  ReadingStoreResult? _lastResult;

  /// Whether storing is keeping up now.
  ReadingSaveStatus get status => _status;

  /// [status], each time it changes: while storing works, to saving and back
  /// to idle for each sample, about once a second. A broadcast stream; closes
  /// on [close]. Never carries errors.
  Stream<ReadingSaveStatus> get statuses => _statuses.stream;

  /// Stores [sample], and, if it's the first since none arrived, that
  /// samples started arriving.
  void record(HeartRateSample sample) {
    // Switching from one source to another goes through stopReceiving, so
    // the next sample counts as the first.
    if (!_isReceiving) {
      _isReceiving = true;
      _addEvent(ConnectionEventKind.receiving);
    }
    _addToQueue(_store.pendingReading(StoredReading(sample: sample)));
  }

  /// Stores that samples stopped arriving, for the reason in [kind]
  /// (`lost` or `stopped`), if they were arriving.
  void stopReceiving(ConnectionEventKind kind) {
    if (_isReceiving) {
      _isReceiving = false;
      _addEvent(kind);
    }
  }

  /// Tries to store what's waiting now, such as when the user asks, or the
  /// app comes back to the foreground or is about to leave it. Within
  /// [ReadingRecorderParams.minRetryGap] of a failure, tries once that's
  /// passed instead.
  void saveNow() {
    switch (_state) {
      case _Idle():
        _save(behind: null);
      case _Saving():
        // Once done, it goes on to what's arrived since.
        break;
      case final _CoolingDown coolingDown:
        _moveTo(coolingDown.withSaveAsked());
      case _WaitingToRetry(:final behind, :final timer):
        timer.cancel();
        _save(behind: behind);
      case _Closed():
        break;
    }
  }

  /// Stops trying, and waits for a save already running. What's still
  /// waiting is dropped. The error of a save that failed on a bug reaches
  /// the caller.
  Future<void> close() async {
    Future<void>? saving;
    switch (_state) {
      case _Idle():
        break;
      case _Saving(:final finished):
        saving = finished;
      case _CoolingDown(:final timer) || _WaitingToRetry(:final timer):
        timer.cancel();
      case _Closed(saving: final stillSaving):
        saving = stillSaving;
    }
    // Before awaiting, so nothing starts another save meanwhile.
    _state = _Closed(saving: saving);
    try {
      await saving;
    } finally {
      // Closed even if the save failed; the error still reaches the caller.
      await _statuses.close();
    }
  }

  void _addEvent(ConnectionEventKind kind) {
    _addToQueue(
      _store.pendingConnectionEvent(
        ConnectionEvent(occurredAt: clock.now(), kind: kind),
      ),
    );
  }

  /// Adds [write] to the queue, dropping the oldest write waiting if it's
  /// full, and saves now if nothing else is going on.
  void _addToQueue(PendingWrite write) {
    switch (_state) {
      case _Closed():
        return;
      case _Idle() || _Saving() || _CoolingDown() || _WaitingToRetry():
        break;
    }
    final hadDropped = _unsaved.droppedSome;
    _unsaved.add(write);
    if (_unsaved.droppedSome && !hadDropped) {
      _tracker.logInfo(
        'Readings: dropping the oldest unsaved, '
        'over ${params.maxUnsaved} waiting',
        name: 'readings',
      );
    }
    switch (_state) {
      case _Idle():
        _save(behind: null);
      case _Saving() || _CoolingDown() || _WaitingToRetry():
        // Waits its turn, or for the next try, so a failing store isn't
        // tried once a second.
        _publish();
      case _Closed():
        break;
    }
  }

  /// Starts storing the next batch, or goes idle if nothing's waiting.
  /// [behind] is how the last save failed, or null if it didn't.
  ///
  /// The one way a save starts, and only called when none is running, so
  /// two never overlap.
  void _save({required _Behind? behind}) {
    final batch = _unsaved.startBatch();
    if (batch == null) {
      _moveTo(const _Idle());
      return;
    }
    final finished = _storeBatch(batch, behind: behind);
    // Not awaited: nothing waits for storing, and close() waits for this
    // one. It only throws on a bug in the store; that's left for the zone's
    // error handler to report, and it's tried again as after any other
    // failure.
    unawaited(finished);
    _moveTo(_Saving(finished: finished, behind: behind));
  }

  /// Stores [batch], then moves on to whatever comes next.
  Future<void> _storeBatch(
    UnsavedBatch batch, {
    required _Behind? behind,
  }) async {
    // Failed unless the store says otherwise, so a store that throws, which
    // is a bug, is tried again like one that fails. The error still reaches
    // the caller.
    var result = ReadingStoreResult.failed;
    try {
      // Future.sync makes a store that throws before returning a future
      // fail the same way. Either way this awaits, so _saveFinished runs
      // after _save has moved to _Saving.
      result = await Future.sync(() => _store.addAll(batch.writes));
    } finally {
      _saveFinished(result, batch, behind: behind);
    }
  }

  /// Takes [batch] off the queue and goes on to the next if it was stored.
  /// Otherwise, falls behind, or further behind if it already was.
  void _saveFinished(
    ReadingStoreResult result,
    UnsavedBatch batch, {
    required _Behind? behind,
  }) {
    _note(result);
    final problem = switch (result) {
      ReadingStoreResult.done => null,
      ReadingStoreResult.storageFull => ReadingStorageProblem.full,
      ReadingStoreResult.failed => ReadingStorageProblem.failed,
    };
    if (problem == null) {
      _unsaved.batchStored();
    } else {
      _unsaved.batchFailed();
    }
    switch (_state) {
      case _Closed():
        return;
      case _Idle() || _Saving() || _CoolingDown() || _WaitingToRetry():
        break;
    }
    if (problem == null) {
      _save(behind: null);
      return;
    }
    _moveTo(
      _CoolingDown(
        behind: _Behind(
          problem: problem,
          // Stays the same until storing works again.
          since: behind?.since ?? batch.oldestArrivedAt,
          retryGap: _gapAfter(behind),
        ),
        timer: Timer(params.minRetryGap, _coolDownEnded),
        saveAsked: false,
      ),
    );
  }

  /// How long to wait after a failure that follows [behind]: twice as long
  /// as the last time, up to [ReadingRecorderParams.maxRetryGap].
  Duration _gapAfter(_Behind? behind) => switch (behind) {
    null => params.minRetryGap,
    // dart:math's min takes numbers, not Durations.
    _Behind(:final retryGap) => Duration(
      microseconds: min(
        params.maxRetryGap.inMicroseconds,
        retryGap.inMicroseconds * 2,
      ),
    ),
  };

  /// [ReadingRecorderParams.minRetryGap] has passed since a failure: tries
  /// again if something asked to meanwhile, or it's time to anyway, or else
  /// waits until it is.
  void _coolDownEnded() {
    switch (_state) {
      case _CoolingDown(:final behind, :final saveAsked):
        final left = behind.retryGap - params.minRetryGap;
        if (saveAsked || left <= Duration.zero) {
          _save(behind: behind);
        } else {
          _moveTo(_WaitingToRetry(behind: behind, timer: Timer(left, saveNow)));
        }
      case _Idle() || _Saving() || _WaitingToRetry() || _Closed():
        // Can't happen: only this ends cooling down, or close(), which
        // cancels the timer.
        break;
    }
  }

  void _moveTo(_SaveState state) {
    _state = state;
    _publish();
  }

  /// Sends the status now to [statuses], if it changed.
  void _publish() {
    final status = switch (_state) {
      _Idle() => const ReadingSaveStatus.idle(),
      _Saving(behind: null) => const ReadingSaveStatus.saving(),
      _Saving(:final behind?) ||
      _CoolingDown(:final behind) ||
      _WaitingToRetry(:final behind) => ReadingSaveStatus.behind(
        problem: behind.problem,
        since: behind.since,
        limit: _unsaved.limit,
      ),
      // Stays as it was: nothing's sent once closed.
      _Closed() => _status,
    };
    if (status == _status) {
      return;
    }
    _status = status;
    _statuses.add(status);
  }

  void _note(ReadingStoreResult result) {
    if (result == _lastResult) {
      return;
    }
    _lastResult = result;
    final description = switch (result) {
      ReadingStoreResult.done => 'stored',
      ReadingStoreResult.storageFull =>
        'not stored, storage is full; kept in memory',
      ReadingStoreResult.failed =>
        'not stored, the store failed; kept in memory',
    };
    _tracker.logInfo('Readings: $description', name: 'readings');
  }
}

/// Where [ReadingRecorder]'s saving is up to:
///
/// - [_Idle] → [_Saving] when something arrives.
/// - [_Saving] → [_Saving] again when a batch is stored and more is waiting,
///   or [_Idle] when none is.
/// - [_Saving] → [_CoolingDown] when storing fails.
/// - [_CoolingDown] → [_Saving] once it ends, if something asked for a save
///   or the wait was no longer than that, or else [_WaitingToRetry].
/// - [_WaitingToRetry] → [_Saving] when the wait ends, or something asks.
/// - Any → [_Closed], which is final.
sealed class _SaveState {
  const new();
}

/// Everything is stored.
final class _Idle extends _SaveState {
  const new();
}

/// Storing a batch.
final class _Saving extends _SaveState {
  const new({required this.finished, required this.behind});

  /// Completes once the batch has been stored or has failed, and what comes
  /// next has started.
  final Future<void> finished;

  /// How the last save failed, if this one is trying again.
  final _Behind? behind;
}

/// Storing failed less than [ReadingRecorderParams.minRetryGap] ago, so
/// nothing is tried, whatever asks.
final class _CoolingDown extends _SaveState {
  const new({
    required this.behind,
    required this.timer,
    required this.saveAsked,
  });

  final _Behind behind;

  /// Ends this.
  final Timer timer;

  /// Whether something has asked to save since, so it's tried as soon as
  /// this ends.
  final bool saveAsked;

  _CoolingDown withSaveAsked() =>
      _CoolingDown(behind: behind, timer: timer, saveAsked: true);
}

/// Storing failed a while ago, and is tried again when [timer] ends, or
/// sooner if something asks.
final class _WaitingToRetry extends _SaveState {
  const new({required this.behind, required this.timer});

  final _Behind behind;
  final Timer timer;
}

/// Closed: nothing more is stored.
final class _Closed extends _SaveState {
  const new({required this.saving});

  /// The save that was running, if one was. It may have finished since.
  final Future<void>? saving;
}

/// How saving last failed, and since when it's been failing.
class _Behind {
  const new({
    required this.problem,
    required this.since,
    required this.retryGap,
  });

  final ReadingStorageProblem problem;

  /// When the oldest reading not stored arrived, when it first failed.
  final DateTime since;

  /// How long to wait after this failure before trying again on its own.
  final Duration retryGap;
}
