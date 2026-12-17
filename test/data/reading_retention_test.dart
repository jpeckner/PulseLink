// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pulselink/data/reading_retention.dart';
import 'package:pulselink/data/reading_store.dart';
import 'package:pulselink/domain/heart_rate_sample.dart';
import 'package:pulselink/domain/stored_reading.dart';

import '../helpers/beats_per_minute.dart';
import '../helpers/recording_reading_store.dart';
import '../helpers/recording_tracker_service.dart';

final _launch = DateTime.utc(2026, 12, 16, 9);

final _reading = StoredReading(
  sample: HeartRateSample.measured(
    beatsPerMinute: beatsPerMinuteOf(70),
    timestamp: _launch,
    skinContact: SkinContact.detected,
  ),
);

/// Lets the store's futures, and the results they carry, complete.
Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  late RecordingReadingStore store;
  late RecordingTrackerService tracker;
  late ReadingRetention retention;
  late DateTime now;

  setUp(() {
    store = RecordingReadingStore();
    tracker = RecordingTrackerService();
    retention = ReadingRetention(store: store, tracker: tracker);
    now = _launch;
  });

  /// Runs [body] with a clock that reads [now], which tests move on.
  Future<void> withTestClock(Future<void> Function() body) =>
      withClock(Clock(() => now), body);

  /// Stores a reading, as SwitchableStrapDataSource would, with the store
  /// answering [result].
  Future<void> store_(ReadingStoreResult result) async {
    store.result = result;
    final _ = await store.addReading(_reading);
  }

  test(
    'keeps readings 30 days, deleting older ones when started, and '
    'notes it',
    () => withTestClock(() async {
      retention.start();
      await _settle();

      expect(store.deletedBefore, [_launch.subtract(const Duration(days: 30))]);
      expect(
        tracker.infos.single.message,
        'Readings before 2026-11-16T09:00:00.000Z: deleted',
      );
    }),
  );

  test(
    'deletes again at the first reading stored a day or more after the '
    'last time',
    () => withTestClock(() async {
      retention.start();

      now = _launch.add(const Duration(hours: 23));
      await store_(ReadingStoreResult.done);
      expect(store.deletedBefore, hasLength(1));

      now = _launch.add(const Duration(days: 1));
      await store_(ReadingStoreResult.done);
      await store_(ReadingStoreResult.done);
      expect(store.deletedBefore, [
        _launch.subtract(const Duration(days: 30)),
        _launch.subtract(const Duration(days: 29)),
      ]);
    }),
  );

  test(
    "deletes nothing more while readings aren't stored",
    () => withTestClock(() async {
      retention.start();
      await _settle();
      now = _launch.add(const Duration(days: 2));
      await store_(ReadingStoreResult.storageFull);
      await store_(ReadingStoreResult.failed);

      expect(store.deletedBefore, hasLength(1));
    }),
  );

  test(
    'a clock set back counts as due',
    () => withTestClock(() async {
      retention.start();
      now = _launch.subtract(const Duration(minutes: 1));
      await store_(ReadingStoreResult.done);

      expect(store.deletedBefore, hasLength(2));
    }),
  );

  test(
    'notes why a deletion failed',
    () => withTestClock(() async {
      store.result = ReadingStoreResult.storageFull;
      retention.start();
      await _settle();
      now = _launch.add(const Duration(days: 1));
      await store_(ReadingStoreResult.done);
      store.result = ReadingStoreResult.failed;
      await _settle();

      expect(tracker.infos.map((info) => info.message), [
        endsWith('2026-11-16T09:00:00.000Z: not deleted, storage is full'),
        endsWith('2026-11-17T09:00:00.000Z: deleted'),
      ]);
    }),
  );

  test(
    'start is safe to call twice',
    () => withTestClock(() async {
      retention
        ..start()
        ..start();

      expect(store.deletedBefore, hasLength(1));
    }),
  );

  test(
    'deletes nothing after close, and start then does nothing',
    () => withTestClock(() async {
      retention.start();
      await retention.close();
      expect(store.hasListeners, isFalse);

      retention.start();
      now = _launch.add(const Duration(days: 1));
      await store_(ReadingStoreResult.done);

      expect(store.deletedBefore, hasLength(1));
    }),
  );

  test(
    "close passes on an unsubscribe failure, and still can't "
    'resubscribe',
    () => withTestClock(() async {
      retention.start();
      store.cancelFailure = StateError('cancel failed');

      await expectLater(retention.close(), throwsStateError);
      store.cancelFailure = null;

      retention.start();
      now = _launch.add(const Duration(days: 1));
      await store_(ReadingStoreResult.done);
      expect(store.deletedBefore, hasLength(1));
    }),
  );
}
