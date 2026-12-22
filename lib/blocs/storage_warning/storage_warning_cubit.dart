// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:pulselink/blocs/storage_warning/storage_warning_state.dart';
import 'package:pulselink/data/reading_recorder.dart';
import 'package:pulselink/data/unsaved_queue.dart';
import 'package:pulselink/domain/stored_reading.dart';

/// Decides what the storage banner says, from how [ReadingRecorder] is
/// keeping up, and when a dismissed warning comes back.
///
/// Dismissing hides the warning showing now, not the problem. It comes back
/// while the app runs when:
/// - it gets worse: the reason changes, or the earliest unsaved readings
///   will soon be, or are being, lost;
/// - it clears and comes back: saving works, then fails again;
/// - it goes on: [remindAfter] after it was dismissed, if it's still there.
class StorageWarningCubit extends Cubit<StorageWarningState> {
  new({required this._recorder, this.remindAfter = const Duration(hours: 1)})
    : super(const StorageWarningState.none());

  /// How long a dismissed warning stays hidden while nothing changes.
  final Duration remindAfter;

  final ReadingRecorder _recorder;
  StreamSubscription<ReadingSaveStatus>? _subscription;

  /// The warning dismissed, while it's hidden.
  StorageWarningNotSaving? _dismissed;

  /// Shows a dismissed warning again, [remindAfter] after it was dismissed.
  Timer? _reminder;

  /// Shows what the recorder's status calls for now, then follows it. Safe
  /// to call more than once; does nothing after [close].
  void start() {
    if (isClosed || _subscription != null) {
      return;
    }
    _onStatus(_recorder.status);
    // No onError: the recorder's statuses never carry errors.
    _subscription = _recorder.statuses.listen(_onStatus);
  }

  /// Tries to save the readings waiting now, or as soon as the recorder
  /// allows. The banner stays until saving works.
  void retryNow() => _recorder.saveNow();

  /// Hides the warning showing now, until it changes or [remindAfter] has
  /// passed. Does nothing if none is showing.
  void dismiss() {
    switch (state) {
      case final StorageWarningNotSaving warning:
        _dismissed = warning;
        _reminder?.cancel();
        _reminder = Timer(remindAfter, _remind);
        _emit(const StorageWarningState.none());
      case StorageWarningNone():
        // Nothing showing to dismiss.
        break;
    }
  }

  void _onStatus(ReadingSaveStatus status) {
    switch (status) {
      case ReadingSaveStatusIdle() || ReadingSaveStatusSaving():
        _forgetDismissal();
        _emit(const StorageWarningState.none());
      case ReadingSaveStatusBehind(:final problem, :final since, :final limit):
        final warning = StorageWarningNotSaving(
          problem: problem,
          since: since,
          limit: limit,
        );
        if (_dismissed case final dismissed?
            when !_isWorse(warning, than: dismissed)) {
          return;
        }
        _forgetDismissal();
        _emit(warning);
    }
  }

  /// Shows a dismissed warning again, if there's still one to show.
  void _remind() {
    _forgetDismissal();
    _onStatus(_recorder.status);
  }

  void _forgetDismissal() {
    _dismissed = null;
    _reminder?.cancel();
    _reminder = null;
  }

  /// Whether [warning] should show although [than] was dismissed: its
  /// reason changed, or it's closer to losing readings.
  static bool _isWorse(
    StorageWarningNotSaving warning, {
    required StorageWarningNotSaving than,
  }) {
    final reasonChanged = switch ((warning.problem, than.problem)) {
      (ReadingStorageProblem.full, ReadingStorageProblem.full) ||
      (ReadingStorageProblem.failed, ReadingStorageProblem.failed) => false,
      (ReadingStorageProblem.full, ReadingStorageProblem.failed) ||
      (ReadingStorageProblem.failed, ReadingStorageProblem.full) => true,
    };
    return reasonChanged || _closeness(warning.limit) > _closeness(than.limit);
  }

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
      await _subscription?.cancel();
    } finally {
      // Closed even if unsubscribing failed; the error still reaches the
      // caller.
      await super.close();
    }
  }
}
