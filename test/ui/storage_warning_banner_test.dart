// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulselink/blocs/storage_warning/storage_warning_cubit.dart';
import 'package:pulselink/blocs/storage_warning/storage_warning_state.dart';
import 'package:pulselink/data/low_storage_monitor.dart';
import 'package:pulselink/data/reading_recorder.dart';
import 'package:pulselink/data/reading_store.dart';
import 'package:pulselink/domain/heart_rate_sample.dart';
import 'package:pulselink/ui/live/storage_warning_banner.dart';

import '../helpers/beats_per_minute.dart';
import '../helpers/english.dart';
import '../helpers/recording_reading_store.dart';
import '../helpers/recording_tracker_service.dart';
import '../helpers/stub_device_storage.dart';

void main() {
  group('StorageWarningBanner', () {
    late RecordingReadingStore store;
    late ReadingRecorder recorder;
    late StubDeviceStorage deviceStorage;
    late LowStorageMonitor lowStorage;
    late StorageWarningCubit cubit;

    setUp(() {
      store = RecordingReadingStore();
      // Near at 7 waiting, so a few samples get there.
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
    });

    /// A test of the banner, which closes the recorder at its end: that
    /// cancels its retry timers at once, before the test checks none is
    /// left pending, which happens before tear-downs run.
    void testBanner(String description, WidgetTesterCallback body) =>
        testWidgets(description, (tester) async {
          await body(tester);
          // In real time: closing awaits cancels that fake time doesn't
          // run. The recorder cancels its timers as soon as it's called.
          await tester.runAsync(() async {
            await recorder.close();
            await cubit.close();
          });
        });

    Future<void> pumpBanner(WidgetTester tester) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(children: [StorageWarningBanner(cubit: cubit)]),
        ),
      ),
    );

    /// Records [count] samples, and lets storing them run.
    Future<void> record(WidgetTester tester, {int count = 1}) async {
      for (var i = 0; i < count; i++) {
        recorder.record(
          HeartRateSample.measured(
            beatsPerMinute: beatsPerMinuteOf(70),
            timestamp: clock.now(),
            skinContact: SkinContact.detected,
          ),
        );
      }
      // Storing, then the cubit's state, then the frame.
      await tester.runAsync(pumpEventQueue);
      await tester.pump();
    }

    /// When the readings not saved start, by the cubit's state.
    DateTime since() => switch (cubit.state) {
      StorageWarningNotSaving(:final since) => since.toLocal(),
      StorageWarningNone() ||
      StorageWarningNearlyFull() => fail('No warning of readings not saved'),
    };

    testBanner('takes no space with nothing to say', (tester) async {
      await pumpBanner(tester);
      await record(tester);

      expect(find.byType(MaterialBanner), findsNothing);
    });

    testBanner('says the phone is full, since when, as a live region', (
      tester,
    ) async {
      store.result = ReadingStoreResult.storageFull;
      await pumpBanner(tester);
      await record(tester);

      expect(find.text(english.storageFullBanner(since())), findsOneWidget);
      expect(find.text(english.retryNowButton), findsOneWidget);
      expect(find.text(english.dismissButton), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Semantics && (widget.properties.liveRegion ?? false),
        ),
        findsOneWidget,
      );
    });

    testBanner("says readings can't be saved, for another reason", (
      tester,
    ) async {
      store.result = ReadingStoreResult.failed;
      await pumpBanner(tester);
      await record(tester);

      expect(find.text(english.storageFailedBanner(since())), findsOneWidget);
      expect(find.text(english.unsavedLimitNear), findsNothing);
    });

    testBanner('says when readings will soon be, or are being, lost', (
      tester,
    ) async {
      store.result = ReadingStoreResult.failed;
      await pumpBanner(tester);
      // The receiving event and 6 readings make 7: near.
      await record(tester, count: 6);
      expect(find.text(english.unsavedLimitNear), findsOneWidget);

      await record(tester, count: 2);
      expect(find.text(english.unsavedLimitNear), findsNothing);
      expect(find.text(english.unsavedLimitReached), findsOneWidget);
    });

    testBanner('warns when the phone is nearly full, with only Dismiss', (
      tester,
    ) async {
      await pumpBanner(tester);
      deviceStorage.bytes = 100 * 1000 * 1000;
      lowStorage.check();
      await tester.runAsync(pumpEventQueue);
      await tester.pump();

      expect(find.text(english.storageNearlyFullBanner), findsOneWidget);
      expect(find.text(english.retryNowButton), findsNothing);

      await tester.tap(find.text(english.dismissButton));
      await tester.pump();
      expect(find.byType(MaterialBanner), findsNothing);
    });

    testBanner('Dismiss hides it', (tester) async {
      store.result = ReadingStoreResult.failed;
      await pumpBanner(tester);
      await record(tester);

      await tester.tap(find.text(english.dismissButton));
      await tester.pump();

      expect(find.byType(MaterialBanner), findsNothing);
    });

    testBanner('Retry now saves, and the banner goes once it works', (
      tester,
    ) async {
      store.result = ReadingStoreResult.failed;
      await pumpBanner(tester);
      await record(tester);
      // Fails at 0 and 5 s, so the timer waits until 15 s; at 11 s, more
      // than 5 s after a failure, Retry now tries at once.
      await tester.pump(const Duration(seconds: 11));
      store.result = ReadingStoreResult.done;

      await tester.tap(find.text(english.retryNowButton));
      await tester.runAsync(pumpEventQueue);
      await tester.pump();

      expect(store.readings, hasLength(1));
      expect(find.byType(MaterialBanner), findsNothing);
    });

    testBanner('fits a 320 px wide screen without overflow', (tester) async {
      tester.view
        ..physicalSize = const Size(320, 640)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      store.result = ReadingStoreResult.storageFull;
      await pumpBanner(tester);
      await record(tester, count: 8);

      expect(find.text(english.unsavedLimitReached), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
