// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pulselink/data/low_storage_monitor.dart';
import 'package:pulselink/data/reading_store.dart';

import '../helpers/stub_device_storage.dart';

const int _mb = 1000 * 1000;

void main() {
  late StubDeviceStorage storage;
  late StreamController<ReadingStoreResult> saves;
  late LowStorageMonitor monitor;
  late List<bool> changes;

  setUp(() {
    storage = StubDeviceStorage();
    saves = StreamController<ReadingStoreResult>.broadcast(sync: true);
    monitor = LowStorageMonitor(storage: storage, saves: saves.stream);
    changes = [];
    monitor.changes.listen(changes.add);
  });

  tearDown(() => saves.close());

  /// Answers [bytes] to a check asked for now, and lets it finish.
  Future<void> checkWith(int? bytes) async {
    storage.bytes = bytes;
    monitor.check();
    await pumpEventQueue();
  }

  group('nearly full', () {
    test('is false until a check says otherwise', () async {
      expect(monitor.isNearlyFull, isFalse);
      await checkWith(roomyBytes);
      expect(monitor.isNearlyFull, isFalse);
      expect(changes, isEmpty);
    });

    test('under 500 MB free, and not again until over 750 MB', () async {
      await checkWith(500 * _mb);
      expect(monitor.isNearlyFull, isFalse);

      await checkWith(500 * _mb - 1);
      expect(monitor.isNearlyFull, isTrue);

      // Between the lines, it stays as it was.
      await checkWith(600 * _mb);
      await checkWith(750 * _mb);
      expect(monitor.isNearlyFull, isTrue);

      await checkWith(750 * _mb + 1);
      expect(monitor.isNearlyFull, isFalse);

      await checkWith(600 * _mb);
      expect(monitor.isNearlyFull, isFalse);
      expect(changes, [true, false]);
    });

    test("stays as it was when the phone can't say", () async {
      await checkWith(100 * _mb);
      await checkWith(null);
      expect(monitor.isNearlyFull, isTrue);
      expect(changes, [true]);
    });
  });

  group('checks', () {
    test('when started, once however often it is', () async {
      storage.bytes = 100 * _mb;
      monitor
        ..start()
        ..start();
      await pumpEventQueue();
      expect(storage.calls, 1);
      expect(monitor.isNearlyFull, isTrue);
    });

    test('as soon as a save finds storage full', () async {
      monitor.start();
      await pumpEventQueue();

      saves.add(ReadingStoreResult.storageFull);
      await pumpEventQueue();
      saves.add(ReadingStoreResult.storageFull);
      await pumpEventQueue();

      expect(storage.calls, 3);
    });

    test('at most every 15 minutes as other saves finish', () {
      fakeAsync((async) {
        withClock(async.getClock(DateTime.utc(2026, 12, 18, 9)), () {
          monitor.start();
          async.flushMicrotasks();
          expect(storage.calls, 1);

          for (var minute = 0; minute < 30; minute++) {
            async.elapse(const Duration(minutes: 1));
            saves
              ..add(ReadingStoreResult.done)
              ..add(ReadingStoreResult.failed);
            async.flushMicrotasks();
          }

          // At 15 and 30 minutes.
          expect(storage.calls, 3);
        });
      });
    });

    test('at the next save after the clock is set back', () async {
      var now = DateTime.utc(2026, 12, 18, 9);
      await withClock(Clock(() => now), () async {
        monitor.start();
        await pumpEventQueue();
        expect(storage.calls, 1);

        now = now.subtract(const Duration(minutes: 1));
        saves.add(ReadingStoreResult.done);
        await pumpEventQueue();
        expect(storage.calls, 2);

        // Then every 15 minutes again, by the clock as it is now.
        saves.add(ReadingStoreResult.done);
        await pumpEventQueue();
        expect(storage.calls, 2);
      });
    });

    test('one at a time, checking again once if asked during one', () async {
      storage.gate = Completer<void>();
      monitor.check();
      await pumpEventQueue();
      monitor
        ..check()
        ..check();
      // Asked for after the running check read 64 GB.
      storage.bytes = 100 * _mb;
      await pumpEventQueue();
      expect(storage.calls, 1);

      storage.gate?.complete();
      await pumpEventQueue();

      expect(storage.calls, 2);
      expect(monitor.isNearlyFull, isTrue);
    });
  });

  group('close', () {
    test('stops checking, and closes changes', () async {
      monitor.start();
      await pumpEventQueue();
      var changesDone = false;
      monitor.changes.listen(null, onDone: () => changesDone = true);

      await monitor.close();
      monitor
        ..check()
        ..start();
      saves.add(ReadingStoreResult.storageFull);
      await pumpEventQueue();

      expect(storage.calls, 1);
      expect(changesDone, isTrue);
    });

    test('waits for a check already running, and ignores its answer', () async {
      storage
        ..gate = Completer<void>()
        ..bytes = 100 * _mb;
      monitor.check();
      await pumpEventQueue();
      var closed = false;
      unawaited(monitor.close().then((_) => closed = true));
      await pumpEventQueue();
      expect(closed, isFalse);

      storage.gate?.complete();
      await pumpEventQueue();

      expect(closed, isTrue);
      expect(monitor.isNearlyFull, isFalse);
      expect(changes, isEmpty);
    });

    test('passes on a check that failed on a bug, and still closes '
        'changes', () async {
      storage
        ..gate = Completer<void>()
        ..failure = StateError('broken');
      monitor.check();
      await pumpEventQueue();
      var changesDone = false;
      monitor.changes.listen(null, onDone: () => changesDone = true);

      final closing = monitor.close();
      storage.gate?.complete();

      await expectLater(closing, throwsStateError);
      expect(changesDone, isTrue);
    });
  });
}
