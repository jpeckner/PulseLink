// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pulselink/data/reading_recorder.dart';
import 'package:pulselink/data/reading_store.dart';
import 'package:pulselink/data/unsaved_queue.dart';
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

StoredReading _reading(int bpm) => StoredReading(sample: _sample(bpm));

/// A store that notes when each [addAll] starts, by the clock.
class _TimedStore extends RecordingReadingStore {
  final attempts = <DateTime>[];

  @override
  Future<ReadingStoreResult> addAll(List<PendingWrite> writes) {
    attempts.add(clock.now());
    return super.addAll(writes);
  }
}

/// A store whose [addAll] fails on a bug once [gate] opens.
class _BrokenStore extends RecordingReadingStore {
  @override
  Future<ReadingStoreResult> addAll(List<PendingWrite> writes) async {
    await gate?.future;
    throw StateError('a bug');
  }
}

/// A store whose [addAll] throws, on a bug, on the attempts in [throwsOn],
/// counting from 1.
class _BuggyStore extends _TimedStore {
  new({required this.throwsOn});

  final Set<int> throwsOn;

  @override
  Future<ReadingStoreResult> addAll(List<PendingWrite> writes) async {
    final result = await super.addAll(writes);
    if (throwsOn.contains(attempts.length)) {
      throw StateError('a bug');
    }
    return result;
  }
}

void main() {
  late _TimedStore store;
  late RecordingTrackerService tracker;

  setUp(() {
    store = _TimedStore();
    tracker = RecordingTrackerService();
  });

  ReadingRecorder recorderWith({int maxUnsaved = 14400, int batchSize = 100}) =>
      ReadingRecorder(
        store: store,
        tracker: tracker,
        params: ReadingRecorderParams(
          maxUnsaved: maxUnsaved,
          batchSize: batchSize,
        ),
      );

  /// Runs [body] in fake time, with the clock starting at [_now].
  void inFakeTime(void Function(FakeAsync async) body) =>
      fakeAsync((async) => withClock(async.getClock(_now), () => body(async)));

  /// How long after [_now] each attempt to store started.
  List<Duration> attemptTimes() => [
    for (final attempt in store.attempts) attempt.difference(_now),
  ];

  ConnectionEvent event(ConnectionEventKind kind) =>
      ConnectionEvent(occurredAt: _now, kind: kind);

  test('stores each sample, in order, after the event that says samples '
      'started', () {
    inFakeTime((async) {
      recorderWith()
        ..record(_sample(70))
        ..record(_sample(71));
      async.flushMicrotasks();

      expect(store.events, [event(ConnectionEventKind.receiving)]);
      expect(store.readings, [_reading(70), _reading(71)]);
    });
  });

  test('stores when samples start, are lost and stop', () {
    inFakeTime((async) {
      recorderWith()
        ..record(_sample(70))
        ..record(_sample(71))
        ..stopReceiving(ConnectionEventKind.lost)
        // Already stopped: not news.
        ..stopReceiving(ConnectionEventKind.stopped)
        ..record(_sample(72))
        ..stopReceiving(ConnectionEventKind.stopped);
      async.flushMicrotasks();

      expect(store.events, [
        event(ConnectionEventKind.receiving),
        event(ConnectionEventKind.lost),
        event(ConnectionEventKind.receiving),
        event(ConnectionEventKind.stopped),
      ]);
    });
  });

  test('stores what arrives during a save in the same run, and only one '
      'save runs at a time', () {
    inFakeTime((async) {
      store.gate = Completer<void>();
      final recorder = recorderWith()..record(_sample(70));
      async.flushMicrotasks();
      recorder
        ..record(_sample(71))
        ..record(_sample(72))
        ..saveNow();
      async.flushMicrotasks();
      expect(store.batches, hasLength(1));

      store.gate?.complete();
      async.flushMicrotasks();

      expect(store.mostInFlight, 1);
      expect(store.readings, [_reading(70), _reading(71), _reading(72)]);
      // The receiving event, then what arrived while it was stored.
      expect(store.batches.map((batch) => batch.length), [1, 3]);
    });
  });

  test('stores a backlog in batches, oldest first', () {
    inFakeTime((async) {
      store.nextResults.add(ReadingStoreResult.failed);
      final recorder = recorderWith(batchSize: 3);
      for (var bpm = 60; bpm < 67; bpm++) {
        recorder.record(_sample(bpm));
      }
      async.elapse(const Duration(seconds: 5));

      // The receiving event failed alone; the samples arrived during it.
      expect(store.batches.map((batch) => batch.length), [1, 3, 3, 2]);
      expect(store.readings, [
        for (var bpm = 60; bpm < 67; bpm++) _reading(bpm),
      ]);
      expect(recorder.status, const ReadingSaveStatus.idle());
    });
  });

  test('is saving while something is being stored, and idle before and '
      'after', () {
    inFakeTime((async) {
      store.gate = Completer<void>();
      final recorder = recorderWith();
      final statuses = <ReadingSaveStatus>[];
      recorder.statuses.listen(statuses.add);
      expect(recorder.status, const ReadingSaveStatus.idle());

      // The event is stored first, then the sample: one save after another,
      // without going idle between them.
      recorder.record(_sample(70));
      async.flushMicrotasks();
      expect(recorder.status, const ReadingSaveStatus.saving());

      store.gate?.complete();
      async.flushMicrotasks();
      expect(store.batches, hasLength(2));
      expect(statuses, const [
        ReadingSaveStatus.saving(),
        ReadingSaveStatus.idle(),
      ]);
    });
  });

  group('when storing fails', () {
    test('keeps what arrives in memory, says since when, and tries again '
        'only on a timer', () {
      inFakeTime((async) {
        store.result = ReadingStoreResult.storageFull;
        final recorder = recorderWith();
        final statuses = <ReadingSaveStatus>[];
        recorder.statuses.listen(statuses.add);
        recorder.record(_sample(70));
        async.elapse(const Duration(seconds: 1));
        recorder.record(_sample(71));
        async.elapse(const Duration(seconds: 1));
        recorder.record(_sample(72));
        async.flushMicrotasks();

        // New samples don't try again.
        expect(store.attempts, hasLength(1));
        expect(statuses, [
          const ReadingSaveStatus.saving(),
          ReadingSaveStatus.behind(
            problem: ReadingStorageProblem.full,
            since: _now,
            limit: UnsavedLimit.farOff,
          ),
        ]);

        store.result = ReadingStoreResult.done;
        async.elapse(const Duration(seconds: 3));

        expect(store.readings, [_reading(70), _reading(71), _reading(72)]);
        expect(statuses.last, const ReadingSaveStatus.idle());
      });
    });

    test('keeps the same "since" across tries, and changes only the '
        'reason', () {
      inFakeTime((async) {
        store.nextResults.addAll([
          ReadingStoreResult.storageFull,
          ReadingStoreResult.failed,
        ]);
        store.result = ReadingStoreResult.failed;
        final recorder = recorderWith()..record(_sample(70));
        async.elapse(const Duration(seconds: 3));
        recorder.record(_sample(71));
        async.elapse(const Duration(seconds: 3));

        expect(
          recorder.status,
          ReadingSaveStatus.behind(
            problem: ReadingStorageProblem.failed,
            since: _now,
            limit: UnsavedLimit.farOff,
          ),
        );
      });
    });

    test('waits 5 seconds, doubling to at most a minute, and back to 5 '
        'seconds after a success', () {
      inFakeTime((async) {
        store.result = ReadingStoreResult.failed;
        final recorder = recorderWith()..record(_sample(70));
        async.elapse(const Duration(seconds: 5 + 10 + 20 + 40 + 60 + 60));

        expect(attemptTimes(), [
          for (final seconds in [0, 5, 15, 35, 75, 135, 195])
            Duration(seconds: seconds),
        ]);

        store
          ..attempts.clear()
          ..nextResults.add(ReadingStoreResult.done);
        async.elapse(const Duration(seconds: 60));
        recorder.record(_sample(71));
        async.elapse(const Duration(seconds: 5));

        // 255 s: stored. Then 255 s: fails again, and 260 s: tries again.
        expect(attemptTimes(), [
          const Duration(seconds: 255),
          const Duration(seconds: 255),
          const Duration(seconds: 260),
        ]);
      });
    });

    test('never tries again within 5 seconds of a failure, whatever asks, '
        'and runs one try for many asks', () {
      inFakeTime((async) {
        store.result = ReadingStoreResult.failed;
        final recorder = recorderWith()..record(_sample(70));
        async.flushMicrotasks();
        for (var second = 0; second < 5; second++) {
          recorder
            ..saveNow()
            ..saveNow();
          async.elapse(const Duration(seconds: 1));
        }
        // 5 s: the try saveNow asked for, which is also the timer's.
        expect(attemptTimes(), [Duration.zero, const Duration(seconds: 5)]);

        // Asked for 2 s after that failure: tried at the 5-second mark, not
        // waiting for the 10-second timer.
        async.elapse(const Duration(seconds: 2));
        recorder.saveNow();
        async.elapse(const Duration(seconds: 2));
        expect(store.attempts, hasLength(2));
        async.elapse(const Duration(seconds: 1));
        expect(attemptTimes().last, const Duration(seconds: 10));

        // Every gap between tries is at least 5 seconds.
        recorder.saveNow();
        async.elapse(const Duration(minutes: 3));
        final times = attemptTimes();
        for (var i = 1; i < times.length; i++) {
          expect(
            times[i] - times[i - 1],
            greaterThanOrEqualTo(const Duration(seconds: 5)),
          );
        }
      });
    });

    test('tries at once when asked, once 5 seconds have passed', () {
      inFakeTime((async) {
        store.nextResults.add(ReadingStoreResult.failed);
        final recorder = recorderWith()..record(_sample(70));
        async.elapse(const Duration(seconds: 4));
        expect(store.attempts, hasLength(1));

        // The 5-second timer stores it.
        async.elapse(const Duration(seconds: 1));
        expect(store.readings, [_reading(70)]);

        // Fails at 5 s and at 10 s, so the timer waits until 20 s.
        store.nextResults.addAll([
          ReadingStoreResult.failed,
          ReadingStoreResult.failed,
        ]);
        recorder.record(_sample(71));
        async.elapse(const Duration(seconds: 12));
        expect(attemptTimes(), [
          for (final seconds in [0, 5, 5, 10]) Duration(seconds: seconds),
        ]);

        // 7 s after the last failure: asking tries now.
        recorder.saveNow();
        async.flushMicrotasks();
        expect(attemptTimes().last, const Duration(seconds: 17));
        expect(store.readings, [_reading(70), _reading(71)]);
      });
    });

    test('drops the oldest past the limit, never one being stored, and '
        'says so once', () {
      inFakeTime((async) {
        store.result = ReadingStoreResult.storageFull;
        final recorder = recorderWith(maxUnsaved: 3)..record(_sample(70));
        async.flushMicrotasks();
        store.gate = Completer<void>();
        async.elapse(const Duration(seconds: 5));
        // The receiving event and 70 are being stored now.
        for (var bpm = 71; bpm < 75; bpm++) {
          recorder.record(_sample(bpm));
        }
        store
          ..result = ReadingStoreResult.done
          ..gate?.complete()
          ..gate = null;
        async.flushMicrotasks();

        // The limit counts what's in flight, so only 74 was left beside it.
        expect(store.readings, [_reading(70), _reading(74)]);
        expect(
          tracker.infos.where((info) => info.message.contains('dropping')),
          hasLength(1),
        );
      });
    });

    test('says when the limit is near, then reached, and stays there until '
        'storing works', () {
      inFakeTime((async) {
        store.result = ReadingStoreResult.failed;
        // Near at 7 of 8 waiting.
        final recorder = recorderWith(maxUnsaved: 8)..record(_sample(60));
        async.flushMicrotasks();
        final limits = <UnsavedLimit>[];
        recorder.statuses.listen(
          (status) => switch (status) {
            ReadingSaveStatusBehind(:final limit) => limits.add(limit),
            ReadingSaveStatusIdle() || ReadingSaveStatusSaving() => null,
          },
        );
        // The receiving event and 60 wait; 61 to 65 make 7, 66 makes 8 and
        // 67 is one too many.
        for (var bpm = 61; bpm < 68; bpm++) {
          recorder.record(_sample(bpm));
        }
        async.flushMicrotasks();
        expect(limits, [UnsavedLimit.near, UnsavedLimit.reached]);

        store.result = ReadingStoreResult.done;
        async.elapse(const Duration(seconds: 5));
        expect(recorder.status, const ReadingSaveStatus.idle());
        // The receiving event was dropped.
        expect(store.readings, hasLength(8));
      });
    });

    test('says some were dropped', () {
      inFakeTime((async) {
        store.result = ReadingStoreResult.failed;
        final recorder = recorderWith(maxUnsaved: 2)..record(_sample(70));
        async.flushMicrotasks();
        recorder
          ..record(_sample(71))
          ..record(_sample(72));

        expect(
          recorder.status,
          ReadingSaveStatus.behind(
            problem: ReadingStorageProblem.failed,
            since: _now,
            limit: UnsavedLimit.reached,
          ),
        );
      });
    });
  });

  test('says some were dropped while the save that failed was running', () {
    inFakeTime((async) {
      store
        ..result = ReadingStoreResult.failed
        ..gate = Completer<void>();
      final recorder = recorderWith(maxUnsaved: 2)..record(_sample(70));
      async.flushMicrotasks();
      recorder.record(_sample(71));
      store.gate?.complete();
      async.flushMicrotasks();

      expect(
        recorder.status,
        ReadingSaveStatus.behind(
          problem: ReadingStorageProblem.failed,
          since: _now,
          limit: UnsavedLimit.reached,
        ),
      );
    });
  });

  group('when the store throws, on a bug', () {
    /// Runs [body] in fake time, and returns what reached the zone's error
    /// handler.
    List<Object> errorsFrom(void Function(FakeAsync async) body) {
      final errors = <Object>[];
      inFakeTime(
        (async) =>
            runZonedGuarded(() => body(async), (error, _) => errors.add(error)),
      );
      return errors;
    }

    test('counts it as a failure, and tries again as for any other', () {
      final errors = errorsFrom((async) {
        store = _BuggyStore(throwsOn: {1})..result = ReadingStoreResult.failed;
        final recorder = recorderWith()..record(_sample(70));
        async.flushMicrotasks();

        expect(
          recorder.status,
          ReadingSaveStatus.behind(
            problem: ReadingStorageProblem.failed,
            since: _now,
            limit: UnsavedLimit.farOff,
          ),
        );
        async.elapse(const Duration(seconds: 1));
        recorder.record(_sample(71));
        async.flushMicrotasks();
        // Not once a sample.
        expect(store.attempts, hasLength(1));

        store.result = ReadingStoreResult.done;
        async.elapse(const Duration(seconds: 4));
        expect(store.readings, [_reading(70), _reading(71)]);
        expect(recorder.status, const ReadingSaveStatus.idle());
      });

      expect(errors, [isA<StateError>()]);
    });

    test('while already behind, still tries again on its own', () {
      final errors = errorsFrom((async) {
        store = _BuggyStore(throwsOn: {2})..result = ReadingStoreResult.failed;
        final recorder = recorderWith()..record(_sample(70));
        async.elapse(const Duration(seconds: 5));
        store.result = ReadingStoreResult.done;
        async.elapse(const Duration(minutes: 1));

        // 5 s: throws. 15 s: stored.
        expect(attemptTimes(), [
          for (final seconds in [0, 5, 15]) Duration(seconds: seconds),
        ]);
        expect(store.readings, [_reading(70)]);
        expect(recorder.status, const ReadingSaveStatus.idle());
      });

      expect(errors, [isA<StateError>()]);
    });
  });

  test('notes how storing goes only when it changes', () {
    inFakeTime((async) {
      store.nextResults.addAll([
        ReadingStoreResult.done,
        ReadingStoreResult.done,
        ReadingStoreResult.storageFull,
        ReadingStoreResult.storageFull,
        ReadingStoreResult.failed,
      ]);
      final recorder = recorderWith()..record(_sample(70));
      async.flushMicrotasks();
      recorder.record(_sample(71));
      async.elapse(const Duration(minutes: 1));

      expect(tracker.infos.map((info) => info.message), [
        'Readings: stored',
        'Readings: not stored, storage is full; kept in memory',
        'Readings: not stored, the store failed; kept in memory',
        'Readings: stored',
      ]);
      expect(tracker.infos.map((info) => info.name), everyElement('readings'));
    });
  });

  group('close', () {
    test('stops trying, and closes statuses', () {
      inFakeTime((async) {
        store.result = ReadingStoreResult.failed;
        final recorder = recorderWith()..record(_sample(70));
        async.flushMicrotasks();
        var statusesDone = false;
        recorder.statuses.listen(null, onDone: () => statusesDone = true);

        unawaited(recorder.close());
        async
          ..flushMicrotasks()
          ..elapse(const Duration(minutes: 5));
        recorder.record(_sample(71));
        async.flushMicrotasks();

        expect(store.attempts, hasLength(1));
        expect(statusesDone, isTrue);
      });
    });

    test('waits for a save already running', () {
      inFakeTime((async) {
        store.gate = Completer<void>();
        final recorder = recorderWith()..record(_sample(70));
        async.flushMicrotasks();
        var closed = false;
        unawaited(recorder.close().then((_) => closed = true));
        async.flushMicrotasks();
        expect(closed, isFalse);

        store.gate?.complete();
        async.flushMicrotasks();
        expect(closed, isTrue);
        // What was waiting behind it is dropped.
        expect(store.events, [event(ConnectionEventKind.receiving)]);
        expect(store.readings, isEmpty);
      });
    });

    test('stops a retry that was still some way off', () {
      inFakeTime((async) {
        store.result = ReadingStoreResult.failed;
        final recorder = recorderWith()..record(_sample(70));
        // Fails at 0 and 5 s, so the next try is at 15 s.
        async.elapse(const Duration(seconds: 12));

        unawaited(recorder.close());
        recorder.saveNow();
        async.elapse(const Duration(minutes: 5));

        expect(attemptTimes(), [Duration.zero, const Duration(seconds: 5)]);
      });
    });

    test('closing again waits for the same save', () {
      inFakeTime((async) {
        store.gate = Completer<void>();
        final recorder = recorderWith()..record(_sample(70));
        unawaited(recorder.close());
        var closed = false;
        unawaited(recorder.close().then((_) => closed = true));
        async.flushMicrotasks();
        expect(closed, isFalse);

        store.gate?.complete();
        async.flushMicrotasks();
        expect(closed, isTrue);
      });
    });

    test('passes on a save that failed on a bug, and still closes '
        'statuses', () async {
      final broken = _BrokenStore()..gate = Completer<void>();
      final recorder = ReadingRecorder(store: broken, tracker: tracker)
        ..record(_sample(70));
      var statusesDone = false;
      recorder.statuses.listen(null, onDone: () => statusesDone = true);
      await pumpEventQueue();

      final closing = recorder.close();
      broken.gate?.complete();

      await expectLater(closing, throwsStateError);
      expect(statusesDone, isTrue);
    });
  });
}
