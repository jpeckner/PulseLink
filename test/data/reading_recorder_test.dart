// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pulselink/data/reading_recorder.dart';
import 'package:pulselink/data/reading_store.dart';
import 'package:pulselink/domain/heart_rate_sample.dart';
import 'package:pulselink/domain/stored_reading.dart';

import '../helpers/beats_per_minute.dart';
import '../helpers/recording_reading_store.dart';
import '../helpers/recording_tracker_service.dart';

final _now = DateTime.utc(2026, 12, 16, 9);

HeartRateSample _sample(int bpm) => HeartRateSample.measured(
  beatsPerMinute: beatsPerMinuteOf(bpm),
  timestamp: _now,
  skinContact: SkinContact.detected,
);

void main() {
  late RecordingReadingStore store;
  late RecordingTrackerService tracker;
  late ReadingRecorder recorder;

  setUp(() {
    store = RecordingReadingStore();
    tracker = RecordingTrackerService();
    recorder = ReadingRecorder(store: store, tracker: tracker);
  });

  /// Runs [body] with the clock fixed at [_now], so events' times are
  /// predictable.
  Future<void> atNow(Future<void> Function() body) =>
      withClock(Clock.fixed(_now), body);

  ConnectionEvent event(ConnectionEventKind kind) =>
      ConnectionEvent(occurredAt: _now, kind: kind);

  test('stores each sample', () async {
    recorder
      ..record(_sample(70))
      ..record(_sample(71));
    await pumpEventQueue();

    expect(store.readings, [
      StoredReading(sample: _sample(70)),
      StoredReading(sample: _sample(71)),
    ]);
  });

  test(
    'stores when samples start, are lost and stop',
    () => atNow(() async {
      recorder
        ..record(_sample(70))
        ..record(_sample(71))
        ..stopReceiving(ConnectionEventKind.lost)
        // Already stopped: not news.
        ..stopReceiving(ConnectionEventKind.stopped)
        ..record(_sample(72))
        ..stopReceiving(ConnectionEventKind.stopped);
      await pumpEventQueue();

      expect(store.events, [
        event(ConnectionEventKind.receiving),
        event(ConnectionEventKind.lost),
        event(ConnectionEventKind.receiving),
        event(ConnectionEventKind.stopped),
      ]);
    }),
  );

  test('notes how storing goes only when it changes', () async {
    for (final result in [
      ReadingStoreResult.done,
      ReadingStoreResult.done,
      ReadingStoreResult.storageFull,
      ReadingStoreResult.storageFull,
      ReadingStoreResult.failed,
    ]) {
      store.result = result;
      recorder.record(_sample(70));
      await pumpEventQueue();
    }

    expect(tracker.infos.map((info) => info.message), [
      'Readings: stored',
      'Readings: not stored, storage is full',
      'Readings: not stored, the store failed',
    ]);
    expect(tracker.infos.map((info) => info.name), everyElement('readings'));
  });
}
