// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pulselink/blocs/storage_warning/storage_warning_cubit.dart';
import 'package:pulselink/blocs/storage_warning/storage_warning_state.dart';
import 'package:pulselink/data/low_storage_monitor.dart';
import 'package:pulselink/data/reading_recorder.dart';
import 'package:pulselink/data/reading_store.dart';
import 'package:pulselink/data/unsaved_queue.dart';
import 'package:pulselink/domain/heart_rate_sample.dart';
import 'package:pulselink/domain/stored_reading.dart';

import '../helpers/beats_per_minute.dart';
import '../helpers/recording_reading_store.dart';
import '../helpers/recording_tracker_service.dart';
import '../helpers/stub_device_storage.dart';

final _now = DateTime.utc(2026, 12, 18, 9);

const int _mb = 1000 * 1000;

HeartRateSample _sample() => HeartRateSample.measured(
  beatsPerMinute: beatsPerMinuteOf(70),
  timestamp: clock.now(),
  skinContact: SkinContact.detected,
);

StorageWarningState _notSaving(
  ReadingStorageProblem problem, {
  UnsavedLimit limit = UnsavedLimit.farOff,
}) =>
    StorageWarningState.notSaving(problem: problem, since: _now, limit: limit);

void main() {
  late RecordingReadingStore store;
  late ReadingRecorder recorder;
  late StubDeviceStorage deviceStorage;
  late LowStorageMonitor lowStorage;
  late StorageWarningCubit cubit;
  late List<StorageWarningState> states;

  /// Runs [body] in fake time, from [_now], with a recorder that keeps at
  /// most 8 unsaved, so near is 7, and a cubit following it.
  void inFakeTime(void Function(FakeAsync async) body) => fakeAsync(
    (async) => withClock(async.getClock(_now), () {
      store = RecordingReadingStore();
      recorder = ReadingRecorder(
        store: store,
        tracker: RecordingTrackerService(),
        params: const ReadingRecorderParams(maxUnsaved: 8),
      );
      deviceStorage = StubDeviceStorage();
      lowStorage = LowStorageMonitor(
        storage: deviceStorage,
        saves: store.addResults,
      );
      cubit = StorageWarningCubit(recorder: recorder, lowStorage: lowStorage)
        ..start();
      states = [];
      cubit.stream.listen(states.add);
      body(async);
    }),
  );

  /// Records a sample and lets storing it run.
  void record(FakeAsync async, {int count = 1}) {
    for (var i = 0; i < count; i++) {
      recorder.record(_sample());
    }
    async.flushMicrotasks();
  }

  test('says nothing while readings are saved', () {
    inFakeTime((async) {
      record(async, count: 3);
      expect(cubit.state, const StorageWarningState.none());
      expect(states, isEmpty);
    });
  });

  test("says when readings aren't saved, and why, until they are", () {
    inFakeTime((async) {
      store.result = ReadingStoreResult.storageFull;
      record(async);
      expect(cubit.state, _notSaving(ReadingStorageProblem.full));

      store.result = ReadingStoreResult.done;
      async.elapse(const Duration(seconds: 5));
      expect(cubit.state, const StorageWarningState.none());
    });
  });

  test('retryNow asks the recorder to save now', () {
    inFakeTime((async) {
      store.result = ReadingStoreResult.failed;
      record(async);
      // Fails at 0 and 5 s, so the timer waits until 15 s; at 11 s, more
      // than 5 s after a failure, asking tries at once.
      async.elapse(const Duration(seconds: 11));
      final attempts = store.batches.length;
      store.result = ReadingStoreResult.done;

      cubit.retryNow();
      async.flushMicrotasks();

      expect(store.batches, hasLength(attempts + 1));
      expect(cubit.state, const StorageWarningState.none());
    });
  });

  group('a dismissed warning', () {
    test('stays hidden while nothing changes', () {
      inFakeTime((async) {
        store.result = ReadingStoreResult.failed;
        record(async);
        cubit.dismiss();
        async.elapse(const Duration(minutes: 59));
        record(async);

        expect(cubit.state, const StorageWarningState.none());
      });
    });

    test('comes back when the reason changes', () {
      inFakeTime((async) {
        store.result = ReadingStoreResult.failed;
        record(async);
        cubit.dismiss();
        store.result = ReadingStoreResult.storageFull;
        async.elapse(const Duration(seconds: 5));

        expect(cubit.state, _notSaving(ReadingStorageProblem.full));
      });
    });

    test('comes back as the limit nears, and again once it is reached', () {
      inFakeTime((async) {
        store.result = ReadingStoreResult.failed;
        // The receiving event and a reading wait.
        record(async);
        cubit.dismiss();
        // 4 more make 6: still far off.
        record(async, count: 4);
        expect(cubit.state, const StorageWarningState.none());

        record(async);
        expect(
          cubit.state,
          _notSaving(ReadingStorageProblem.failed, limit: UnsavedLimit.near),
        );

        cubit.dismiss();
        record(async);
        expect(cubit.state, const StorageWarningState.none());
        record(async);
        expect(
          cubit.state,
          _notSaving(ReadingStorageProblem.failed, limit: UnsavedLimit.reached),
        );
      });
    });

    test('comes back when saving works, then fails again', () {
      inFakeTime((async) {
        store.result = ReadingStoreResult.failed;
        record(async);
        cubit.dismiss();
        store.result = ReadingStoreResult.done;
        async.elapse(const Duration(seconds: 5));
        expect(cubit.state, const StorageWarningState.none());

        store.result = ReadingStoreResult.failed;
        record(async);
        expect(
          cubit.state,
          StorageWarningState.notSaving(
            problem: ReadingStorageProblem.failed,
            since: _now.add(const Duration(seconds: 5)),
            limit: UnsavedLimit.farOff,
          ),
        );
      });
    });

    test('comes back after an hour if it goes on', () {
      inFakeTime((async) {
        store.result = ReadingStoreResult.failed;
        record(async);
        cubit.dismiss();
        async.elapse(const Duration(minutes: 59));
        expect(cubit.state, const StorageWarningState.none());

        async.elapse(const Duration(minutes: 1));
        expect(cubit.state, _notSaving(ReadingStorageProblem.failed));
      });
    });

    test("doesn't come back after an hour if saving worked meanwhile", () {
      inFakeTime((async) {
        store.result = ReadingStoreResult.failed;
        record(async);
        cubit.dismiss();
        store.result = ReadingStoreResult.done;
        async.elapse(const Duration(hours: 1));

        expect(cubit.state, const StorageWarningState.none());
        expect(states, [
          _notSaving(ReadingStorageProblem.failed),
          const StorageWarningState.none(),
        ]);
      });
    });
  });

  group('a nearly full phone', () {
    const nearlyFull = StorageWarningState.nearlyFull();

    /// Has the phone report [bytes] free, and lets the check finish.
    void freeSpace(FakeAsync async, int bytes) {
      deviceStorage.bytes = bytes;
      lowStorage.check();
      async.flushMicrotasks();
    }

    test('is warned about until space is freed', () {
      inFakeTime((async) {
        freeSpace(async, 100 * _mb);
        expect(cubit.state, nearlyFull);

        freeSpace(async, 800 * _mb);
        expect(cubit.state, const StorageWarningState.none());
        expect(states, [nearlyFull, const StorageWarningState.none()]);
      });
    });

    test('is outranked by readings not being saved', () {
      inFakeTime((async) {
        freeSpace(async, 100 * _mb);
        store.result = ReadingStoreResult.storageFull;
        record(async);
        expect(cubit.state, _notSaving(ReadingStorageProblem.full));

        store.result = ReadingStoreResult.done;
        async.elapse(const Duration(seconds: 5));
        expect(cubit.state, nearlyFull);
      });
    });

    test('stays hidden once dismissed, while it goes on', () {
      inFakeTime((async) {
        freeSpace(async, 100 * _mb);
        cubit.dismiss();
        freeSpace(async, 90 * _mb);
        record(async);
        async.elapse(const Duration(minutes: 59));

        expect(cubit.state, const StorageWarningState.none());
      });
    });

    test('comes back once dismissed when readings stop being saved', () {
      inFakeTime((async) {
        freeSpace(async, 100 * _mb);
        cubit.dismiss();
        store.result = ReadingStoreResult.storageFull;
        record(async);

        expect(cubit.state, _notSaving(ReadingStorageProblem.full));
      });
    });

    test('comes back once dismissed when space is freed, then runs low '
        'again', () {
      inFakeTime((async) {
        freeSpace(async, 100 * _mb);
        cubit.dismiss();
        freeSpace(async, 800 * _mb);
        freeSpace(async, 100 * _mb);

        expect(cubit.state, nearlyFull);
      });
    });

    test('comes back an hour after it was dismissed', () {
      inFakeTime((async) {
        freeSpace(async, 100 * _mb);
        cubit.dismiss();
        async.elapse(const Duration(hours: 1));

        expect(cubit.state, nearlyFull);
      });
    });

    test('shows when saving works again after a dismissed warning that '
        "readings weren't saved", () {
      inFakeTime((async) {
        freeSpace(async, 100 * _mb);
        store.result = ReadingStoreResult.storageFull;
        record(async);
        cubit.dismiss();
        store.result = ReadingStoreResult.done;
        async.elapse(const Duration(seconds: 5));

        expect(cubit.state, nearlyFull);
      });
    });
  });

  test('dismissing does nothing with no warning showing', () {
    inFakeTime((async) {
      cubit.dismiss();
      async.elapse(const Duration(hours: 2));
      expect(states, isEmpty);
    });
  });

  test('close cancels the reminder and stops following the recorder', () async {
    // Real time: closing awaits a cancel that fake time doesn't run.
    final failingStore = RecordingReadingStore()
      ..result = ReadingStoreResult.failed;
    final realRecorder = ReadingRecorder(
      store: failingStore,
      tracker: RecordingTrackerService(),
    )..record(_sample());
    final realCubit = StorageWarningCubit(
      recorder: realRecorder,
      lowStorage: roomyMonitor(),
      remindAfter: const Duration(milliseconds: 10),
    )..start();
    final seen = <StorageWarningState>[];
    realCubit.stream.listen(seen.add);
    await pumpEventQueue();
    realCubit.dismiss();

    await realCubit.close();
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(realCubit.isClosed, isTrue);
    // Shown, then dismissed, and not shown again by the reminder.
    expect(seen, hasLength(2));
    expect(seen.first, isA<StorageWarningNotSaving>());
    expect(seen.last, const StorageWarningState.none());
    await realRecorder.close();
  });

  test('close still closes the cubit if unsubscribing fails', () async {
    final failing = StreamController<ReadingSaveStatus>();
    addTearDown(failing.close);
    final failingRecorder = _FailingStatusesRecorder(failing.stream);
    final failingCubit = StorageWarningCubit(
      recorder: failingRecorder,
      lowStorage: roomyMonitor(),
    )..start();
    failing.onCancel = () => Future<void>.error(StateError('cancel failed'));

    await expectLater(failingCubit.close(), throwsStateError);
    expect(failingCubit.isClosed, isTrue);
  });
}

/// A recorder whose statuses come from [_statuses], for a stream that fails
/// to unsubscribe.
class _FailingStatusesRecorder extends ReadingRecorder {
  new(this._statuses)
    : super(store: RecordingReadingStore(), tracker: RecordingTrackerService());

  final Stream<ReadingSaveStatus> _statuses;

  @override
  Stream<ReadingSaveStatus> get statuses => _statuses;
}
