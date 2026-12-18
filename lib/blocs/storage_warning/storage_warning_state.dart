// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:pulselink/data/reading_recorder.dart';
import 'package:pulselink/domain/stored_reading.dart';

part 'storage_warning_state.freezed.dart';

/// The warning the storage banner shows, if any. It never blocks the app:
/// the heart rate shows whatever it says.
@freezed
sealed class StorageWarningState with _$StorageWarningState {
  /// Nothing to warn about, or the warning was dismissed.
  const factory none() = StorageWarningNone;

  /// The phone is nearly out of space, though readings are still being
  /// saved.
  const factory nearlyFull() = StorageWarningNearlyFull;

  /// Readings since [since] aren't being saved, for the reason in
  /// [problem]; they're kept in memory and saving is tried again. [limit]
  /// says whether the earliest of them will soon be, or are being, lost.
  const factory notSaving({
    required ReadingStorageProblem problem,
    required DateTime since,
    required UnsavedLimit limit,
  }) = StorageWarningNotSaving;
}
