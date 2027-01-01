// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:pulselink/domain/average_heart_rate.dart';
import 'package:pulselink/domain/beats_per_minute.dart';
import 'package:pulselink/domain/heart_rate_sample.dart';
import 'package:pulselink/domain/stored_reading.dart';

part 'heart_rate_history.freezed.dart';

/// How long the heart rate can go without a reading before it counts as
/// missing: the live screen calls the last one stale, and the history shows
/// a gap.
const Duration readingGapThreshold = Duration(seconds: 10);

/// The heart rate over a short stretch with no gap in it: one reading, or up
/// to a minute of them.
@freezed
abstract class HeartRateSpan with _$HeartRateSpan {
  const factory({
    /// When the stretch's first reading was measured.
    required DateTime firstAt,

    /// When its last reading was measured: [firstAt], if it has only one.
    required DateTime lastAt,
    required BeatsPerMinute lowest,
    required AverageHeartRate average,
    required BeatsPerMinute highest,
  }) = _HeartRateSpan;

  /// A single reading.
  factory reading(MeasuredHeartRateSample sample) => HeartRateSpan(
    firstAt: sample.timestamp,
    lastAt: sample.timestamp,
    lowest: sample.beatsPerMinute,
    average: AverageHeartRate.of(sample.beatsPerMinute),
    highest: sample.beatsPerMinute,
  );
}

/// Why there's a gap in the readings.
enum HeartRateGapReason {
  /// The connection failed, such as the strap dropping or Bluetooth being
  /// switched off.
  connectionLost,

  /// The user switched to another strap, or to or from demo data.
  stopped,

  /// Nothing recorded says why, such as when the app was closed, or the
  /// strap was sending but had no heart rate.
  unknown,
}

/// A stretch of more than [readingGapThreshold] with no heart rate, between
/// two readings, which may be outside the range a history covers.
@freezed
abstract class HeartRateGap with _$HeartRateGap {
  const factory({
    /// When the last reading before it was measured.
    required DateTime start,

    /// When the first reading after it was measured.
    required DateTime end,
    required HeartRateGapReason reason,
  }) = _HeartRateGap;
}

/// The heart rate over a range of time, split wherever there's a gap, so a
/// gap can never be drawn as if it were readings.
///
/// The only way to get one is [HeartRateHistory.between], so [runs] and
/// [gaps] always match. That's why it has no copyWith, which could change
/// one without the other.
@Freezed(
  copyWith: false,
  // With one case they'd add nothing, and freezed can't generate them for a
  // private constructor.
  map: FreezedMapOptions.none,
  when: FreezedWhenOptions.none,
)
abstract class HeartRateHistory with _$HeartRateHistory {
  const factory _({
    /// Stretches with no gap in them, oldest first. None is empty.
    required List<List<HeartRateSpan>> runs,

    /// The gaps between [runs], and at either end of them, oldest first.
    /// Empty if [runs] is.
    required List<HeartRateGap> gaps,
  }) = _HeartRateHistory;

  /// Splits [spans] at each gap, and finds each gap's reason in [events].
  /// Both must be oldest first.
  ///
  /// [before] and [after] are when the nearest readings on either side of
  /// the range were measured, or null if there are none. A gap that crosses
  /// the edge of the range runs from or to one of them, so [events] must
  /// reach that far too.
  factory between({
    required DateTime? before,
    required List<HeartRateSpan> spans,
    required DateTime? after,
    required List<ConnectionEvent> events,
  }) {
    HeartRateGap? gapBetween(DateTime? start, DateTime end) =>
        start != null && end.difference(start) > readingGapThreshold
        ? HeartRateGap(
            start: start,
            end: end,
            reason: _reason(start, end, events),
          )
        : null;

    final runs = <List<HeartRateSpan>>[];
    final gaps = <HeartRateGap>[];
    var run = <HeartRateSpan>[];
    var previousAt = before;
    for (final span in spans) {
      if (gapBetween(previousAt, span.firstAt) case final gap?) {
        gaps.add(gap);
        // Empty if the gap is before the first span.
        if (run.isNotEmpty) {
          runs.add(run);
          run = [];
        }
      }
      run.add(span);
      previousAt = span.lastAt;
    }
    if (run.isNotEmpty) {
      runs.add(run);
      if (after != null) {
        if (gapBetween(previousAt, after) case final gap?) {
          gaps.add(gap);
        }
      }
    }
    return HeartRateHistory._(runs: runs, gaps: gaps);
  }

  /// What the first event from [start] to [end] that ended the readings
  /// says. Later ones, such as a retry failing, are consequences.
  static HeartRateGapReason _reason(
    DateTime start,
    DateTime end,
    List<ConnectionEvent> events,
  ) {
    for (final event in events) {
      if (event.occurredAt.isBefore(start)) {
        continue;
      }
      if (event.occurredAt.isAfter(end)) {
        break;
      }
      switch (event.kind) {
        case ConnectionEventKind.lost:
          return HeartRateGapReason.connectionLost;
        case ConnectionEventKind.stopped:
          return HeartRateGapReason.stopped;
        case ConnectionEventKind.receiving:
          // Readings starting again doesn't say why they ended.
          break;
      }
    }
    return HeartRateGapReason.unknown;
  }
}
