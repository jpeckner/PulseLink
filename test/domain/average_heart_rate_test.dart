// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:flutter_test/flutter_test.dart';
import 'package:pulselink/domain/average_heart_rate.dart';
import 'package:pulselink/domain/beats_per_minute.dart';

import '../helpers/average_heart_rate.dart';
import '../helpers/beats_per_minute.dart';

void main() {
  group('AverageHeartRate', () {
    test('tryFrom accepts 1 to BeatsPerMinute.max, with fractions', () {
      expect(AverageHeartRate.tryFrom(1)?.value, 1);
      expect(AverageHeartRate.tryFrom(72.5)?.value, 72.5);
      expect(
        AverageHeartRate.tryFrom(BeatsPerMinute.max.toDouble())?.value,
        BeatsPerMinute.max,
      );
    });

    test('tryFrom returns null for anything else', () {
      for (final value in [
        0.0,
        0.99,
        -72.0,
        BeatsPerMinute.max + 0.01,
        double.infinity,
        double.nan,
      ]) {
        expect(AverageHeartRate.tryFrom(value), isNull, reason: '$value');
      }
    });

    test('the average of one heart rate is itself', () {
      expect(AverageHeartRate.of(beatsPerMinuteOf(72)), averageHeartRateOf(72));
    });

    test('has value equality', () {
      expect(averageHeartRateOf(72.5), averageHeartRateOf(72.5));
      expect(
        averageHeartRateOf(72.5).hashCode,
        averageHeartRateOf(72.5).hashCode,
      );
      expect(averageHeartRateOf(72.5), isNot(averageHeartRateOf(72.6)));
    });

    test('prints as the bare number', () {
      expect(averageHeartRateOf(72.5).toString(), '72.5');
    });
  });
}
