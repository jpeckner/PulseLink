// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'dart:async';
import 'dart:math';

import 'package:clock/clock.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:pulselink/data/reading_store.dart';
import 'package:pulselink/data/tracker_service.dart';
import 'package:pulselink/domain/heart_rate_sample.dart';
import 'package:pulselink/domain/stored_reading.dart';

part 'reading_recorder.freezed.dart';

/// How close what's waiting to be stored is to [ReadingRecorder]'s limit.
enum UnsavedLimit {
  /// Well under it.
  farOff,

  /// Seven eighths of the way there, about half an hour from it at one
  /// reading a second: soon the oldest will be dropped.
  near,

  /// At it: the oldest are being dropped, to keep memory in bounds.
  reached,
}

/// Whether [ReadingRecorder] is keeping up with what arrives.
@freezed
sealed class ReadingSaveStatus with _$ReadingSaveStatus {
  /// Everything is stored, or being stored now.
  const factory saving() = ReadingSaveStatusSaving;

  /// Storing failed, for the reason in [problem], so what arrived since
  /// [since], by the clock, is kept in memory until it can be stored. It's
  /// lost if the app stops first. [limit] says how close that is to the
  /// most it keeps; once it's reached, the oldest are dropped, so some
  /// since [since] are gone.
  ///
  /// [since] stays the same until storing works again, so it doesn't change
  /// with each reading.
  const factory behind({
    required ReadingStorageProblem problem,
    required DateTime since,
    required UnsavedLimit limit,
  }) = ReadingSaveStatusBehind;
}

/// Stores each sample, and when samples start and stop arriving.
/// `SwitchableStrapDataSource` hands it every sample from the current
/// source. Nothing waits for it: the app shows samples as they arrive, and
/// [statuses] says when they aren't being stored.
///
/// Everything waits in memory, in order, until it's stored. One save runs at
/// a time, storing up to [batchSize] at once, so a backlog clears quickly.
/// When storing fails, it waits before trying again: [minRetryGap] at
/// first, doubling to at most [maxRetryGap], and never less than
/// [minRetryGap] after a failure, whatever asks for it. New samples don't
/// ask while it's behind, so a broken store isn't tried once a second. At
/// most [maxUnsaved] wait: past that, the oldest are dropped.
///
/// It never says where a sample came from: in debug and profile builds, the
/// store notes demo data as each is handed over.
class ReadingRecorder {
  /// Each change in how storing goes is noted to `tracker`.
  new({
    required this._store,
    required this._tracker,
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

  final ReadingStore _store;
  final TrackerService _tracker;

  /// Whether samples are arriving now.
  bool _isReceiving = false;

  /// What's waiting to be stored, oldest first. The first [_inFlight] are
  /// being stored now.
  final _unsaved = <_Unsaved>[];

  /// How many of [_unsaved] the save running now is storing.
  int _inFlight = 0;

  /// Whether any were dropped since something was last stored, even while
  /// a save that then failed was running.
  bool _droppedSinceStored = false;

  /// The save running now, if one is: the only one, since [_requestSave]
  /// starts one only when there's none.
  Future<void>? _saving;

  /// Running after a failure, until another try is allowed.
  Timer? _cooldown;

  /// Whether something asked to save during [_cooldown], so it tries as
  /// soon as that ends.
  bool _saveAfterCooldown = false;

  /// The next try after a failure.
  Timer? _retry;

  /// How long to wait after the next failure, if not [minRetryGap].
  Duration? _retryGap;

  ReadingSaveStatus _status = const ReadingSaveStatus.saving();
  final _statuses = StreamController<ReadingSaveStatus>.broadcast();

  bool _isClosed = false;

  /// The last result noted, so a result is noted only when it changes
  /// rather than once a second.
  ReadingStoreResult? _lastResult;

  /// Whether storing is keeping up now.
  ReadingSaveStatus get status => _status;

  /// [status], each time it changes. A broadcast stream; closes on [close].
  /// Never carries errors.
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
  /// [minRetryGap] of a failure, tries once that's passed instead.
  void saveNow() => _requestSave();

  /// Stops trying, and waits for a save already running. What's still
  /// waiting is dropped. The error of a save that failed on a bug reaches
  /// the caller.
  Future<void> close() async {
    _isClosed = true;
    // Timers first: they can't throw, and none must fire after this.
    _cooldown?.cancel();
    _retry?.cancel();
    try {
      await _saving;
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
  /// full, and saves now unless storing is behind.
  void _addToQueue(PendingWrite write) {
    if (_isClosed) {
      return;
    }
    _unsaved.add((write: write, arrivedAt: clock.now()));
    // Only while storing fails, since otherwise the queue stays short. Never
    // one being stored now.
    final dropping = _unsaved.length > maxUnsaved;
    if (dropping) {
      _unsaved.removeAt(_inFlight);
      _droppedSinceStored = true;
    }
    switch (_status) {
      case ReadingSaveStatusSaving():
        _requestSave();
      case final ReadingSaveStatusBehind behind:
        // Waits for the next try, so a failing store isn't tried once a
        // second.
        _setStatus(
          behind.copyWith(limit: _limitFor(behind.limit, dropping: dropping)),
        );
    }
  }

  /// How close what's waiting is to [maxUnsaved], given it was [before]
  /// and whether the oldest is [dropping] now. Once reached, it stays
  /// reached until storing works again, since what was dropped is gone.
  /// Notes when dropping starts.
  UnsavedLimit _limitFor(UnsavedLimit before, {required bool dropping}) {
    switch (before) {
      case UnsavedLimit.reached:
        return UnsavedLimit.reached;
      case UnsavedLimit.farOff || UnsavedLimit.near:
        if (dropping) {
          _tracker.logInfo(
            'Readings: dropping the oldest unsaved, over $maxUnsaved waiting',
            name: 'readings',
          );
          return UnsavedLimit.reached;
        }
        return _unsaved.length >= maxUnsaved * 7 ~/ 8
            ? UnsavedLimit.near
            : UnsavedLimit.farOff;
    }
  }

  /// Starts a save, unless one is running, nothing's waiting, or a failure
  /// was too recent. The one way a save starts, so two never overlap.
  void _requestSave() {
    if (_isClosed || _saving != null || _unsaved.isEmpty) {
      // A running save stores what's arrived since, before it finishes.
      return;
    }
    if (_cooldown?.isActive ?? false) {
      _saveAfterCooldown = true;
      return;
    }
    _retry?.cancel();
    _retry = null;
    final saving = _saveAll();
    _saving = saving;
    // Not awaited: nothing waits for storing, and close() waits for this
    // one. _saveAll only throws on a bug in the store; that's left for the
    // zone's error handler to report, and the next request tries again.
    unawaited(saving);
  }

  /// Stores what's waiting, a batch at a time, until none is or storing
  /// fails.
  ///
  /// [_requestSave] only calls it with something waiting, so it always
  /// awaits before finishing, and its `finally` runs after [_saving] is set.
  /// It clears [_saving] in the same step as it last finds nothing
  /// waiting, so nothing added in between is left behind.
  Future<void> _saveAll() async {
    try {
      while (!_isClosed && _unsaved.isNotEmpty) {
        _inFlight = min(batchSize, _unsaved.length);
        final batch = _unsaved.take(_inFlight).toList();
        // Future.sync makes a store that throws before returning a future
        // fail the same way.
        final result = await Future.sync(
          () => _store.addAll([for (final unsaved in batch) unsaved.write]),
        );
        _note(result);
        // The batch is never empty, since something was waiting; the
        // clock is only a fallback.
        final oldestArrived = batch.firstOrNull?.arrivedAt ?? clock.now();
        switch (result) {
          case ReadingStoreResult.done:
            // The batch is still at the front: only what's not in flight is
            // ever dropped.
            _unsaved.removeRange(0, _inFlight);
            _retryGap = null;
            _droppedSinceStored = false;
            _setStatus(const ReadingSaveStatus.saving());
          case ReadingStoreResult.storageFull:
            _fellBehind(ReadingStorageProblem.full, oldestArrived);
            return;
          case ReadingStoreResult.failed:
            _fellBehind(ReadingStorageProblem.failed, oldestArrived);
            return;
        }
      }
    } finally {
      _saving = null;
      _inFlight = 0;
    }
  }

  /// Storing failed: says so, and tries again later, no sooner than
  /// [minRetryGap].
  void _fellBehind(ReadingStorageProblem problem, DateTime oldestArrived) {
    if (_isClosed) {
      return;
    }
    _setStatus(switch (_status) {
      ReadingSaveStatusSaving() => ReadingSaveStatus.behind(
        problem: problem,
        since: oldestArrived,
        limit: _limitFor(UnsavedLimit.farOff, dropping: _droppedSinceStored),
      ),
      // Already behind: only the reason can change.
      final ReadingSaveStatusBehind behind => behind.copyWith(problem: problem),
    });
    _saveAfterCooldown = false;
    _cooldown = Timer(minRetryGap, _onCooldownEnd);
    final gap = _retryGap ?? minRetryGap;
    _retry = Timer(gap, _requestSave);
    // dart:math's min takes numbers, not Durations.
    _retryGap = Duration(
      microseconds: min(maxRetryGap.inMicroseconds, gap.inMicroseconds * 2),
    );
  }

  void _onCooldownEnd() {
    if (_saveAfterCooldown) {
      _saveAfterCooldown = false;
      _requestSave();
    }
  }

  void _setStatus(ReadingSaveStatus status) {
    if (status == _status || _isClosed) {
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

/// A write waiting to be stored, and when it arrived, by the clock.
typedef _Unsaved = ({PendingWrite write, DateTime arrivedAt});
