// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:bloc/bloc.dart';
import 'package:pulselink/data/tracker_service.dart';

/// Logs every Bloc and Cubit state change with a timestamp, and reports
/// their errors.
///
/// A first step toward the in-app debug log planned for Milestone 7.
class AppBlocObserver extends BlocObserver {
  /// State changes are noted to `tracker`, and errors reported to it as
  /// non-fatal. A change is noted by its states' types only, never their
  /// values: a state can hold a heart rate, which is health data, and
  /// whatever the tracker gets could reach a crash reporting service.
  /// See docs/security.md.
  const new({required this._tracker});

  final TrackerService _tracker;

  @override
  void onChange(BlocBase<Object?> bloc, Change<Object?> change) {
    super.onChange(bloc, change);
    _tracker.logInfo(
      '${DateTime.now().toIso8601String()} ${bloc.runtimeType}: '
      '${change.currentState.runtimeType} to '
      '${change.nextState.runtimeType}',
      name: 'bloc',
    );
  }

  @override
  void onError(BlocBase<Object?> bloc, Object error, StackTrace stackTrace) {
    _tracker.logError(
      '${DateTime.now().toIso8601String()} ${bloc.runtimeType} error',
      name: 'bloc',
      error: error,
      stackTrace: stackTrace,
    );
    super.onError(bloc, error, stackTrace);
  }
}
