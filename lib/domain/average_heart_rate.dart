// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:meta/meta.dart';
import 'package:pulselink/domain/beats_per_minute.dart';

/// The mean of one or more heart rates, in beats per minute. Unlike a
/// [BeatsPerMinute], which a strap measures in whole beats, it can have a
/// fraction.
///
/// A mean of plausible heart rates is in the same range as they are, from 1
/// to [BeatsPerMinute.max], so the only ways to get one are [tryFrom], which
/// returns null for anything else, and from a single [BeatsPerMinute].
@immutable
final class AverageHeartRate {
  const new _(this.value);

  /// The average of one heart rate: itself.
  new of(BeatsPerMinute beatsPerMinute)
    : value = beatsPerMinute.value.toDouble();

  /// Returns null if [value] is below 1, above [BeatsPerMinute.max], or not
  /// a number.
  static AverageHeartRate? tryFrom(double value) =>
      value >= 1 && value <= BeatsPerMinute.max
      ? AverageHeartRate._(value)
      : null;

  final double value;

  @override
  bool operator ==(Object other) =>
      other is AverageHeartRate && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => '$value';
}
