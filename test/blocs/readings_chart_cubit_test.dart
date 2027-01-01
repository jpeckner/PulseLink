// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pulselink/blocs/readings_chart/readings_chart_cubit.dart';
import 'package:pulselink/blocs/readings_chart/readings_chart_state.dart';
import 'package:pulselink/data/reading_store.dart';
import 'package:pulselink/domain/heart_rate_history.dart';
import 'package:pulselink/domain/heart_rate_sample.dart';
import 'package:pulselink/domain/stored_reading.dart';

import '../helpers/beats_per_minute.dart';
import '../helpers/recording_reading_store.dart';

final _start = DateTime.utc(2026, 12, 23, 9);

void main() {
  group('ReadingsChartCubit', () {
    late RecordingReadingStore store;
    late ReadingsChartCubit cubit;
    late DateTime now;

    MeasuredHeartRateSample sampleAt(DateTime at, {int bpm = 72}) =>
        MeasuredHeartRateSample(
          beatsPerMinute: beatsPerMinuteOf(bpm),
          timestamp: at,
          skinContact: SkinContact.detected,
        );

    HeartRateSpan spanAt(DateTime at, {int bpm = 72}) =>
        HeartRateSpan.reading(sampleAt(at, bpm: bpm));

    /// Stores a reading measured just now, a second after the last.
    Future<HeartRateSpan> storeNext({
      Duration after = const Duration(seconds: 1),
    }) async {
      now = now.add(after);
      final sample = sampleAt(now.subtract(const Duration(milliseconds: 10)));
      final _ = await store.addReading(StoredReading(sample: sample));
      await pumpEventQueue();
      return HeartRateSpan.reading(sample);
    }

    HeartRateHistory history() => switch (cubit.state.content) {
      ReadingsChartLoaded(:final history) => history,
      ReadingsChartLoading() ||
      ReadingsChartFailed() => fail('Not loaded: ${cubit.state.content}'),
    };

    List<List<HeartRateSpan>> runs() => history().runs;

    Future<void> act(void Function() action) async {
      action();
      await pumpEventQueue();
    }

    /// Runs [body] with a clock that reads [now], a fresh store, and the
    /// cubit, not showing yet.
    void chartTest(String description, Future<void> Function() body) =>
        test(description, () async {
          now = _start;
          store = RecordingReadingStore();
          await withClock(Clock(() => now), () async {
            cubit = ReadingsChartCubit(store: store);
            addTearDown(cubit.close);
            await body();
          });
        });

    chartTest('starts loading the last hour, and reads nothing until it '
        'shows', () async {
      await pumpEventQueue();

      expect(cubit.state.range, ChartRange.hour);
      expect(cubit.state.from, _start.subtract(const Duration(hours: 1)));
      expect(cubit.state.to, _start);
      expect(cubit.state.isLatest, isTrue);
      expect(cubit.state.content, const ReadingsChartContent.loading());
      expect(store.queries, isEmpty);
    });

    chartTest('shows what is stored, leaving out readings with no heart '
        'rate, with why there are gaps', () async {
      final first = await storeNext();
      final _ = await store.addReading(
        StoredReading(
          sample: HeartRateSample.unavailable(
            timestamp: now,
            reason: HeartRateUnavailableReason.noSkinContact,
          ),
        ),
      );
      final _ = await store.addConnectionEvent(
        ConnectionEvent(occurredAt: now, kind: ConnectionEventKind.lost),
      );
      final second = await storeNext(after: const Duration(minutes: 1));

      await act(cubit.show);

      expect(runs(), [
        [first],
        [second],
      ]);
      expect(history().gaps, [
        HeartRateGap(
          start: first.lastAt,
          end: second.firstAt,
          reason: HeartRateGapReason.connectionLost,
        ),
      ]);
    });

    chartTest('loads nothing stored as an empty history, not a '
        'failure', () async {
      await act(cubit.show);

      expect(runs(), isEmpty);
    });

    chartTest('adds each new reading as it is stored, reading only what is '
        'new, and moves along', () async {
      final first = await storeNext();
      await act(cubit.show);
      final second = await storeNext();
      final third = await storeNext();

      expect(runs(), [
        [first, second, third],
      ]);
      expect(store.queries.last.from, second.firstAt);
      expect(cubit.state.to, now);
      expect(cubit.state.from, now.subtract(const Duration(hours: 1)));
    });

    chartTest("keeps a gap's reason as new readings are stored", () async {
      final first = await storeNext();
      final _ = await store.addConnectionEvent(
        ConnectionEvent(occurredAt: now, kind: ConnectionEventKind.lost),
      );
      final second = await storeNext(after: const Duration(minutes: 1));
      await act(cubit.show);
      final third = await storeNext();

      // Only what's new was read, but the gap is before that.
      expect(store.queries.last.from, second.firstAt);
      expect(runs(), [
        [first],
        [second, third],
      ]);
      expect(history().gaps, [
        HeartRateGap(
          start: first.lastAt,
          end: second.firstAt,
          reason: HeartRateGapReason.connectionLost,
        ),
      ]);
    });

    chartTest('shows a gap that crosses an edge on both sides of it, with '
        'why', () async {
      final first = await storeNext();
      final _ = await store.addConnectionEvent(
        ConnectionEvent(occurredAt: now, kind: ConnectionEventKind.lost),
      );
      final second = await storeNext(after: const Duration(minutes: 20));
      final gap = HeartRateGap(
        start: first.lastAt,
        end: second.firstAt,
        reason: HeartRateGapReason.connectionLost,
      );
      // The hour now starts halfway through the gap.
      now = now.add(const Duration(minutes: 50));
      await act(cubit.show);
      expect(runs(), [
        [second],
      ]);
      expect(history().gaps, [gap]);

      await act(cubit.showEarlier);
      expect(runs(), [
        [first],
      ]);
      expect(history().gaps, [gap]);
    });

    chartTest('keeps a gap while its start passes the left edge, until its '
        'end does', () async {
      final first = await storeNext();
      final second = await storeNext(after: const Duration(minutes: 20));
      await act(cubit.show);
      HeartRateGap gapTo(HeartRateSpan next, {required HeartRateSpan from}) =>
          HeartRateGap(
            start: from.lastAt,
            end: next.firstAt,
            reason: HeartRateGapReason.unknown,
          );

      final third = await storeNext(after: const Duration(minutes: 50));
      expect(runs(), [
        [second],
        [third],
      ]);
      expect(history().gaps, [
        gapTo(second, from: first),
        gapTo(third, from: second),
      ]);

      final fourth = await storeNext(after: const Duration(minutes: 15));
      expect(runs(), [
        [third],
        [fourth],
      ]);
      expect(history().gaps, [
        gapTo(third, from: second),
        gapTo(fourth, from: third),
      ]);
    });

    chartTest('drops readings as they pass the left edge', () async {
      final _ = await storeNext();
      await act(cubit.show);
      final second = await storeNext(after: const Duration(minutes: 61));

      expect(runs(), [
        [second],
      ]);
    });

    chartTest('reads nothing while hidden, then afresh when it shows '
        'again, keeping what it showed meanwhile', () async {
      final first = await storeNext();
      await act(cubit.show);
      cubit.hide();
      final asked = store.queries.length;
      final second = await storeNext();
      expect(store.queries, hasLength(asked));

      cubit.show();
      expect(runs(), [
        [first],
      ]);
      await pumpEventQueue();
      expect(runs(), [
        [first, second],
      ]);
      expect(store.queries.last.from, cubit.state.from);
    });

    chartTest('showing twice reads once', () async {
      await act(cubit.show);
      await act(cubit.show);

      expect(store.queries, hasLength(1));
    });

    for (final range in [ChartRange.day, ChartRange.week]) {
      chartTest('reads a ${range.name} by the minute, and does not refresh '
          'it for changes too small to see', () async {
        final minute = spanAt(_start.subtract(const Duration(hours: 2)));
        store.minutes.add(minute);
        await act(cubit.show);
        await act(() => cubit.selectRange(range));

        expect(cubit.state.range, range);
        expect(cubit.state.from, _start.subtract(range.length));
        expect(runs(), [
          [minute],
        ]);

        final asked = store.queries.length;
        final _ = await storeNext();
        expect(store.queries, hasLength(asked));
        final _ = await storeNext(after: const Duration(minutes: 2));
        expect(store.queries, hasLength(asked + 1));
        expect(store.queries.last.from, minute.firstAt);
      });
    }

    chartTest('replaces the last minute as more of it is stored', () async {
      final at = _start.subtract(const Duration(seconds: 30));
      store.minutes.add(spanAt(at));
      await act(cubit.show);
      await act(() => cubit.selectRange(ChartRange.day));

      final grown = spanAt(at).copyWith(
        lastAt: at.add(const Duration(seconds: 20)),
        highest: beatsPerMinuteOf(90),
      );
      store.minutes
        ..clear()
        ..add(grown);
      final _ = await storeNext(after: const Duration(seconds: 15));

      expect(runs(), [
        [grown],
      ]);
    });

    chartTest('goes back in time, where new readings change nothing, and '
        'forward again to the latest', () async {
      final old = await storeNext();
      now = now.add(const Duration(minutes: 90));
      await act(cubit.show);
      expect(runs(), isEmpty);
      final latestFrom = cubit.state.from;

      await act(cubit.showEarlier);
      expect(cubit.state.to, latestFrom);
      expect(cubit.state.isLatest, isFalse);
      expect(runs(), [
        [old],
      ]);

      final asked = store.queries.length;
      final next = await storeNext();
      expect(store.queries, hasLength(asked));

      await act(cubit.showLater);
      expect(cubit.state.isLatest, isTrue);
      expect(cubit.state.to, now);
      expect(runs(), [
        [next],
      ]);

      // Nothing later than now.
      final latest = cubit.state;
      await act(cubit.showLater);
      expect(cubit.state, latest);
    });

    chartTest('goes forward one stretch at a time', () async {
      await act(cubit.show);
      await act(cubit.showEarlier);
      await act(cubit.showEarlier);
      await act(cubit.showLater);

      expect(cubit.state.isLatest, isFalse);
      expect(cubit.state.to, _start.subtract(const Duration(hours: 1)));
    });

    chartTest('goes back no further than readings are kept', () async {
      await act(cubit.show);
      await act(() => cubit.selectRange(ChartRange.week));
      for (var weeks = 0; weeks < 10; weeks++) {
        await act(cubit.showEarlier);
      }

      expect(cubit.state.canShowEarlier, isFalse);
      // The first week that reaches 30 days back.
      expect(cubit.state.from, _start.subtract(const Duration(days: 35)));
    });

    chartTest('changing the range keeps the time it ends at', () async {
      await act(cubit.show);
      await act(cubit.showEarlier);
      final end = cubit.state.to;
      await act(() => cubit.selectRange(ChartRange.day));

      expect(cubit.state.to, end);
      expect(cubit.state.isLatest, isFalse);
    });

    chartTest('says so when the store fails, and tries again when '
        'asked', () async {
      final reading = await storeNext();
      store.failsQueries = true;
      await act(cubit.show);
      expect(cubit.state.content, const ReadingsChartContent.failed());

      store.failsQueries = false;
      cubit.tryAgain();
      expect(cubit.state.content, const ReadingsChartContent.loading());
      await pumpEventQueue();
      expect(runs(), [
        [reading],
      ]);
    });

    chartTest('says so when only the connection events cannot be '
        'read', () async {
      final reading = await storeNext();
      store.failsEventQueries = true;
      await act(cubit.show);
      expect(cubit.state.content, const ReadingsChartContent.failed());

      store.failsEventQueries = false;
      await act(cubit.tryAgain);
      expect(runs(), [
        [reading],
      ]);
    });

    chartTest('says so when only the readings past the edges cannot be '
        'read', () async {
      final reading = await storeNext();
      store.failsEdgeQueries = true;
      await act(cubit.show);
      expect(cubit.state.content, const ReadingsChartContent.failed());

      store.failsEdgeQueries = false;
      await act(cubit.tryAgain);
      expect(runs(), [
        [reading],
      ]);
    });

    chartTest('after a failure, reads everything again once a reading is '
        'stored', () async {
      final first = await storeNext();
      store.failsQueries = true;
      await act(cubit.show);

      store.failsQueries = false;
      final second = await storeNext();
      expect(runs(), [
        [first, second],
      ]);
    });

    chartTest('a failed save asks for nothing', () async {
      await act(cubit.show);
      final asked = store.queries.length;
      store.result = ReadingStoreResult.failed;
      final _ = await storeNext();

      expect(store.queries, hasLength(asked));
    });

    chartTest('drops an answer that a later choice overtook', () async {
      store.minutes.add(spanAt(_start.subtract(const Duration(hours: 2))));
      final slow = store.queryGate = Completer<void>();
      cubit.show();
      store.queryGate = null;
      await act(() => cubit.selectRange(ChartRange.day));
      final day = cubit.state;
      expect(runs(), hasLength(1));

      slow.complete();
      await pumpEventQueue();
      expect(cubit.state, day);
    });

    chartTest('an answer after close changes nothing', () async {
      final slow = store.queryGate = Completer<void>();
      cubit.show();
      await cubit.close();
      slow.complete();
      await pumpEventQueue();

      expect(cubit.state.content, const ReadingsChartContent.loading());
      expect(store.hasListeners, isFalse);
      // Does nothing once closed.
      await act(cubit.show);
      await act(cubit.tryAgain);
    });

    chartTest('closes even if unsubscribing fails, and passes the failure '
        'on', () async {
      final failing = ReadingsChartCubit(store: store);
      await act(failing.show);
      final failure = store.cancelFailure = Exception('cancel');

      await expectLater(failing.close(), throwsA(failure));
      expect(failing.isClosed, isTrue);
    });
  });
}
