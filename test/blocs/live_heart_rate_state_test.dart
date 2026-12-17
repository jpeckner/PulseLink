// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:flutter_test/flutter_test.dart';
import 'package:pulselink/blocs/live_heart_rate/live_heart_rate_state.dart';
import 'package:pulselink/domain/heart_rate_sample.dart';
import 'package:pulselink/domain/heart_rate_source.dart';
import 'package:pulselink/domain/strap_connection_failure.dart';

import '../helpers/beats_per_minute.dart';

void main() {
  group('LiveHeartRateState.heartRateSource', () {
    test('is a strap with no strap picked, never demo', () {
      expect(
        const LiveHeartRateState.noStrap().heartRateSource,
        HeartRateSource.strap,
      );
    });

    for (final heartRateSource in HeartRateSource.values) {
      final sample = HeartRateSample.measured(
        beatsPerMinute: beatsPerMinuteOf(72),
        timestamp: DateTime.utc(2026, 12, 15),
        skinContact: SkinContact.detected,
      );
      final states = {
        'waiting': LiveHeartRateState.waiting(heartRateSource: heartRateSource),
        'reading': LiveHeartRateState.reading(
          sample: sample,
          isStale: false,
          heartRateSource: heartRateSource,
        ),
        'connectionFailed': LiveHeartRateState.connectionFailed(
          failure: const StrapConnectionFailure.connectionLost(),
          heartRateSource: heartRateSource,
        ),
      };
      for (final MapEntry(key: name, value: state) in states.entries) {
        test('passes on ${heartRateSource.name} when $name', () {
          expect(state.heartRateSource, heartRateSource);
        });
      }
    }
  });
}
