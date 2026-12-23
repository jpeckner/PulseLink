// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:pulselink/domain/heart_rate_history.dart';

part 'readings_chart_state.freezed.dart';

/// How much time the chart shows at once.
enum ChartRange {
  hour(Duration(hours: 1)),
  day(Duration(days: 1)),
  week(Duration(days: 7));

  new(this.length);

  final Duration length;
}

/// What the chart of stored readings shows.
@freezed
abstract class ReadingsChartState with _$ReadingsChartState {
  const factory({
    required ChartRange range,

    /// The time at the chart's left edge.
    required DateTime from,

    /// The time at its right edge.
    required DateTime to,

    /// Whether it ends now, and follows new readings as they're stored.
    required bool isLatest,

    /// Whether there may be readings before [from].
    required bool canShowEarlier,
    required ReadingsChartContent content,
  }) = _ReadingsChartState;
}

/// What's between the chart's edges.
@freezed
sealed class ReadingsChartContent with _$ReadingsChartContent {
  /// Being read from the store.
  const factory loading() = ReadingsChartLoading;

  /// What's stored, which may be nothing.
  const factory loaded(HeartRateHistory history) = ReadingsChartLoaded;

  /// It couldn't be read. Never shown as an empty history.
  const factory failed() = ReadingsChartFailed;
}
