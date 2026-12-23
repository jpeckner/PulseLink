// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:pulselink/blocs/storage_warning/storage_warning_state.dart';
import 'package:pulselink/data/low_storage_monitor.dart';
import 'package:pulselink/data/reading_recorder.dart';
import 'package:pulselink/data/unsaved_queue.dart';
import 'package:pulselink/domain/stored_reading.dart';

/// Decides what the storage banner says, from how [ReadingRecorder] is
/// keeping up and whether [LowStorageMonitor] finds the phone nearly full,
/// and when a dismissed warning comes back.
///
/// Readings not being saved outranks a nearly full phone. Dismissing hides
/// the warning showing now, not the problem. It comes back while the app
/// runs when:
/// - it gets worse or changes: another warning, another reason readings
///   aren't saved, or the earliest unsaved readings will soon be, or are
///   being, lost;
/// - it clears and comes back: saving works, or space is freed, then the
///   problem returns;
/// - it goes on: [remindAfter] after it was dismissed, if it's still there.
class StorageWarningCubit extends Cubit<StorageWarningState> {
  new({
    required this._recorder,
    required this._lowStorage,
    this.remindAfter = const Duration(hours: 1),
  }) : super(const StorageWarningState.none());

  /// How long a dismissed warning stays hidden while nothing changes.
  final Duration remindAfter;

  final ReadingRecorder _recorder;
  final LowStorageMonitor _lowStorage;
  StreamSubscription<ReadingSaveStatus>? _statusSubscription;
  StreamSubscription<bool>? _lowStorageSubscription;

  /// The warning dismissed, while it's hidden.
  StorageWarningState? _dismissed;

  /// Shows a dismissed warning again, [remindAfter] after it was dismissed.
  Timer? _reminder;

  /// Shows what the recorder and the free space call for now, then follows
  /// them. Safe to call more than once; does nothing after [close].
  void start() {
    if (isClosed || _statusSubscription != null) {
      return;
    }
    _update();
    // No onError: neither stream ever carries errors.
    _statusSubscription = _recorder.statuses.listen((_) => _update());
    _lowStorageSubscription = _lowStorage.changes.listen((_) => _update());
  }

  /// Tries to save the readings waiting now, or as soon as the recorder
  /// allows. The banner stays until saving works.
  void retryNow() => _recorder.saveNow();

  /// Hides the warning showing now, until it changes or [remindAfter] has
  /// passed. Does nothing if none is showing.
  void dismiss() {
    switch (state) {
      case StorageWarningNotSaving() || StorageWarningNearlyFull():
        _dismissed = state;
        _reminder?.cancel();
        _reminder = Timer(remindAfter, _remind);
        _emit(const StorageWarningState.none());
      case StorageWarningNone():
        // Nothing showing to dismiss.
        break;
    }
  }

  /// The warning the recorder's status and the free space call for.
  StorageWarningState _warning() => switch (_recorder.status) {
    ReadingSaveStatusBehind(:final problem, :final since, :final limit) =>
      StorageWarningState.notSaving(
        problem: problem,
        since: since,
        limit: limit,
      ),
    ReadingSaveStatusIdle() ||
    ReadingSaveStatusSaving() => switch (_lowStorage.isNearlyFull) {
      true => const StorageWarningState.nearlyFull(),
      false => const StorageWarningState.none(),
    },
  };

  void _update() {
    final warning = _warning();
    switch (warning) {
      case StorageWarningNone():
        _forgetDismissal();
        _emit(warning);
      case StorageWarningNotSaving() || StorageWarningNearlyFull():
        if (!_isWorse(warning, than: _dismissed)) {
          return;
        }
        _forgetDismissal();
        _emit(warning);
    }
  }

  /// Shows a dismissed warning again, if there's still one to show.
  void _remind() {
    _forgetDismissal();
    _update();
  }

  void _forgetDismissal() {
    _dismissed = null;
    _reminder?.cancel();
    _reminder = null;
  }

  /// Whether [warning] should show although [than] was dismissed: none
  /// was, or it's another warning, its reason changed, or it's closer to
  /// losing readings.
  static bool _isWorse(
    StorageWarningState warning, {
    required StorageWarningState? than,
  }) => switch (warning) {
    StorageWarningNone() => false,
    StorageWarningNearlyFull() => switch (than) {
      StorageWarningNearlyFull() => false,
      null || StorageWarningNone() || StorageWarningNotSaving() => true,
    },
    final StorageWarningNotSaving now => switch (than) {
      final StorageWarningNotSaving before =>
        _reasonChanged(now.problem, before.problem) ||
            _closeness(now.limit) > _closeness(before.limit),
      null || StorageWarningNone() || StorageWarningNearlyFull() => true,
    },
  };

  static bool _reasonChanged(
    ReadingStorageProblem now,
    ReadingStorageProblem before,
  ) => switch ((now, before)) {
    (ReadingStorageProblem.full, ReadingStorageProblem.full) ||
    (ReadingStorageProblem.failed, ReadingStorageProblem.failed) => false,
    (ReadingStorageProblem.full, ReadingStorageProblem.failed) ||
    (ReadingStorageProblem.failed, ReadingStorageProblem.full) => true,
  };

  /// How close [limit] is to losing readings, for comparing.
  static int _closeness(UnsavedLimit limit) => switch (limit) {
    UnsavedLimit.farOff => 0,
    UnsavedLimit.near => 1,
    UnsavedLimit.reached => 2,
  };

  void _emit(StorageWarningState next) {
    if (!isClosed) {
      emit(next);
    }
  }

  @override
  Future<void> close() async {
    // The timer first: it can't throw, and mustn't fire after closing.
    _reminder?.cancel();
    try {
      // Together, so a failure in one doesn't leave the other unawaited.
      await Future.wait([
        ?_statusSubscription?.cancel(),
        ?_lowStorageSubscription?.cancel(),
      ]);
    } finally {
      // Closed even if unsubscribing failed; the error still reaches the
      // caller.
      await super.close();
    }
  }
}
