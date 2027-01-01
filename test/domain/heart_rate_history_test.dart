// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:flutter_test/flutter_test.dart';
import 'package:pulselink/domain/heart_rate_history.dart';
import 'package:pulselink/domain/heart_rate_sample.dart';
import 'package:pulselink/domain/stored_reading.dart';

import '../helpers/average_heart_rate.dart';
import '../helpers/beats_per_minute.dart';

DateTime _at(int seconds) =>
    DateTime.utc(2026, 12, 23, 9).add(Duration(seconds: seconds));

HeartRateSpan _span(int first, [int? last]) => HeartRateSpan(
  firstAt: _at(first),
  lastAt: _at(last ?? first),
  lowest: beatsPerMinuteOf(70),
  average: averageHeartRateOf(72.5),
  highest: beatsPerMinuteOf(75),
);

ConnectionEvent _event(int seconds, ConnectionEventKind kind) =>
    ConnectionEvent(occurredAt: _at(seconds), kind: kind);

void main() {
  test('a single reading is a span with one time and one heart rate', () {
    final span = HeartRateSpan.reading(
      MeasuredHeartRateSample(
        beatsPerMinute: beatsPerMinuteOf(72),
        timestamp: _at(3),
        skinContact: SkinContact.detected,
      ),
    );

    expect(
      span,
      HeartRateSpan(
        firstAt: _at(3),
        lastAt: _at(3),
        lowest: beatsPerMinuteOf(72),
        average: averageHeartRateOf(72),
        highest: beatsPerMinuteOf(72),
      ),
    );
  });

  group('HeartRateHistory.between', () {
    test('has no runs or gaps without readings, whatever happened', () {
      final history = HeartRateHistory.between(
        before: null,
        after: null,
        spans: [],
        events: [_event(0, ConnectionEventKind.lost)],
      );

      expect(history.runs, isEmpty);
      expect(history.gaps, isEmpty);
    });

    test('keeps readings up to 10 seconds apart in one run', () {
      final spans = [_span(0), _span(10), _span(11, 50), _span(60)];

      final history = HeartRateHistory.between(
        before: null,
        after: null,
        spans: spans,
        events: [],
      );

      expect(history.runs, [spans]);
      expect(history.gaps, isEmpty);
    });

    test('splits where readings are more than 10 seconds apart, measuring '
        "from a span's last reading", () {
      final history = HeartRateHistory.between(
        before: null,
        after: null,
        spans: [_span(0, 40), _span(51), _span(52)],
        events: [],
      );

      expect(history.runs, [
        [_span(0, 40)],
        [_span(51), _span(52)],
      ]);
      expect(history.gaps, [
        HeartRateGap(
          start: _at(40),
          end: _at(51),
          reason: HeartRateGapReason.unknown,
        ),
      ]);
    });

    for (final (what, events, reason) in [
      (
        'the connection failing',
        [_event(12, ConnectionEventKind.lost)],
        HeartRateGapReason.connectionLost,
      ),
      (
        'switching straps',
        [_event(12, ConnectionEventKind.stopped)],
        HeartRateGapReason.stopped,
      ),
      (
        'the first of several events that ended readings',
        [
          _event(12, ConnectionEventKind.lost),
          _event(20, ConnectionEventKind.stopped),
          _event(59, ConnectionEventKind.receiving),
        ],
        HeartRateGapReason.connectionLost,
      ),
      (
        'nothing known, when readings only started again',
        [_event(59, ConnectionEventKind.receiving)],
        HeartRateGapReason.unknown,
      ),
      (
        'nothing known, when the events are outside the gap',
        [
          _event(5, ConnectionEventKind.lost),
          _event(61, ConnectionEventKind.stopped),
        ],
        HeartRateGapReason.unknown,
      ),
    ]) {
      test("a gap's reason is $what", () {
        final history = HeartRateHistory.between(
          before: null,
          after: null,
          spans: [_span(10), _span(60)],
          events: events,
        );

        expect([for (final gap in history.gaps) gap.reason], [reason]);
      });
    }

    test('gives each gap its own reason', () {
      final history = HeartRateHistory.between(
        before: null,
        after: null,
        spans: [_span(0), _span(60), _span(120)],
        events: [
          _event(1, ConnectionEventKind.stopped),
          _event(59, ConnectionEventKind.receiving),
          _event(61, ConnectionEventKind.lost),
        ],
      );

      expect(
        [for (final gap in history.gaps) gap.reason],
        [HeartRateGapReason.stopped, HeartRateGapReason.connectionLost],
      );
    });

    test('has a gap at each edge, back to the reading before and on to the '
        'one after, with why', () {
      final history = HeartRateHistory.between(
        before: _at(0),
        spans: [_span(60), _span(61)],
        after: _at(120),
        events: [
          _event(1, ConnectionEventKind.stopped),
          _event(59, ConnectionEventKind.receiving),
          _event(62, ConnectionEventKind.lost),
        ],
      );

      expect(history.runs, [
        [_span(60), _span(61)],
      ]);
      expect(history.gaps, [
        HeartRateGap(
          start: _at(0),
          end: _at(60),
          reason: HeartRateGapReason.stopped,
        ),
        HeartRateGap(
          start: _at(61),
          end: _at(120),
          reason: HeartRateGapReason.connectionLost,
        ),
      ]);
    });

    test('has no gap at an edge where readings are up to 10 seconds '
        'apart', () {
      final history = HeartRateHistory.between(
        before: _at(0),
        spans: [_span(10)],
        after: _at(20),
        events: [],
      );

      expect(history.gaps, isEmpty);
    });

    test('has no gap at the left edge when a span starts before it', () {
      // A minute's span that was read earlier, and has since reached the
      // edge: the reading before the edge is inside it.
      final history = HeartRateHistory.between(
        before: _at(30),
        spans: [_span(0, 59)],
        after: null,
        events: [],
      );

      expect(history.gaps, isEmpty);
    });

    test('has no gaps without readings, even between two', () {
      final history = HeartRateHistory.between(
        before: _at(0),
        spans: [],
        after: _at(7200),
        events: [],
      );

      expect(history.runs, isEmpty);
      expect(history.gaps, isEmpty);
    });
  });
}
