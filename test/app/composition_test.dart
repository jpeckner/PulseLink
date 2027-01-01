// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulselink/app/composition.dart';
import 'package:pulselink/data/drift/pulselink_database.dart';
import 'package:pulselink/data/drift/row_marker.dart';
import 'package:pulselink/data/reading_store.dart';
import 'package:pulselink/domain/heart_rate_sample.dart';
import 'package:pulselink/domain/stored_reading.dart';
import 'package:pulselink/domain/strap_ble_identifier.dart';
import 'package:pulselink/domain/watch_heart_rate_snapshot.dart';

import '../helpers/app_version.dart';
import '../helpers/beats_per_minute.dart';
import '../helpers/discovered_strap.dart';
import '../helpers/english.dart';
import '../helpers/fake_watch_bridge.dart';
import '../helpers/recording_reading_store.dart';
import '../helpers/recording_tracker_service.dart';
import '../helpers/stub_app_settings.dart';
import '../helpers/stub_device_storage.dart';
import '../helpers/stub_strap_data_source.dart';
import '../helpers/stub_strap_scanner.dart';

void main() {
  group('releaseApp', () {
    late StubStrapScanner scanner;
    late FakeWatchBridge watch;
    late StubStrapDataSource strap;
    late RecordingReadingStore store;
    late StubDeviceStorage deviceStorage;
    late List<StrapBleIdentifier> created;
    late List<RowMarker Function(PulseLinkDatabase)?> markers;

    setUp(() {
      scanner = StubStrapScanner();
      watch = FakeWatchBridge();
      strap = StubStrapDataSource();
      store = RecordingReadingStore();
      deviceStorage = StubDeviceStorage();
      created = [];
      markers = [];
    });

    Future<void> pumpReleaseApp(WidgetTester tester) async {
      await tester.pumpWidget(
        releaseApp(
          AppPlatform(
            strapScanner: scanner,
            appSettings: StubAppSettings(),
            watchBridge: watch,
            appVersion: appVersionOf('1.0.0', '2'),
            openReadingStore: ({createMarker}) {
              markers.add(createMarker);
              return store;
            },
            deviceStorage: deviceStorage,
            tracker: RecordingTrackerService(),
            createStrapSource: (strapId) {
              created.add(strapId);
              return strap;
            },
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('opens the reading store once, with no marker, so nothing '
        'is ever marked as demo data', (tester) async {
      await pumpReleaseApp(tester);

      expect(markers, [null]);
    });

    testWidgets('checks the free space at launch, and warns when the phone '
        'is nearly full', (tester) async {
      deviceStorage.bytes = 100 * 1000 * 1000;
      await pumpReleaseApp(tester);
      await tester.pump();

      expect(deviceStorage.calls, 1);
      expect(find.text(english.storageNearlyFullBanner), findsOneWidget);
    });

    testWidgets("shows the platform's app version", (tester) async {
      await pumpReleaseApp(tester);
      expect(find.text('App Version: 1.0.0 (2)'), findsOneWidget);
    });

    testWidgets('starts with no strap, and nothing simulated or for '
        'debugging', (tester) async {
      await pumpReleaseApp(tester);

      expect(find.text(english.noStrapTitle), findsOneWidget);
      expect(find.text('Demo'), findsNothing);
      expect(find.text('Use demo data'), findsNothing);
      // The debug override's controls, and its title long-press.
      await tester.longPress(find.text(english.appTitle));
      await tester.pump();
      expect(find.textContaining('Override'), findsNothing);
    });

    testWidgets('tells the watch there is no strap, and nothing '
        'simulated', (tester) async {
      await pumpReleaseApp(tester);

      final latest = watch.contexts.last;
      expect(latest.status, const WatchHeartRateStatus.noStrap());
      expect(latest.latestReading, isNull);
    });

    testWidgets('shows the heart rate from a strap once one is picked', (
      tester,
    ) async {
      await pumpReleaseApp(tester);

      // Fixed pumps rather than pumpAndSettle: the picker's progress
      // indicators animate for as long as it scans.
      await tester.tap(
        find.widgetWithText(FilledButton, english.findStrapButton),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      scanner.emit(.found(discoveredStrapOf('polar', 'Polar H10')));
      await tester.pump();
      await tester.tap(find.text('Polar H10'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(created, [strapIdOf('polar')]);
      expect(strap.startCount, 1);
      expect(find.text(english.waitingForData), findsOneWidget);

      strap.emit(
        HeartRateSample.measured(
          beatsPerMinute: beatsPerMinuteOf(72),
          timestamp: clock.now(),
          skinContact: SkinContact.detected,
        ),
      );
      await tester.pump();
      expect(find.text('72'), findsOneWidget);
      expect(find.text('Demo'), findsNothing);
      expect(
        watch.contexts.last.status,
        const WatchHeartRateStatus.receiving(),
      );
      await tester.pump();
      expect(store.readings, hasLength(1));
      expect(store.events.single.kind, ConnectionEventKind.receiving);
      // Old readings are deleted at launch.
      expect(store.deletedBefore, hasLength(1));

      // Lets the reading go stale, so no timer outlives the test.
      await tester.pump(const Duration(seconds: 11));
    });
  });

  group('recordingSource', () {
    late RecordingReadingStore store;
    late StubStrapDataSource strap;

    /// A source storing in [store], which fails at 0 and 5 seconds, so
    /// its own next try is at 15 seconds, and a sample from a strap.
    Future<void> failTwice(WidgetTester tester) async {
      store = RecordingReadingStore()
        ..nextResults.addAll([
          ReadingStoreResult.failed,
          ReadingStoreResult.failed,
        ]);
      strap = StubStrapDataSource();
      final source = recordingSource(
        savingRecorder(store, RecordingTrackerService()),
      );
      addTearDown(source.dispose);
      await source.switchTo(strap);
      strap.emit(
        HeartRateSample.measured(
          beatsPerMinute: beatsPerMinuteOf(72),
          timestamp: clock.now(),
          skinContact: SkinContact.detected,
        ),
      );
      await tester.pump(const Duration(seconds: 11));
      expect(store.batches, hasLength(2));
      expect(store.readings, isEmpty);
    }

    void changeLifecycle(WidgetTester tester, List<AppLifecycleState> states) =>
        states.forEach(tester.binding.handleAppLifecycleStateChanged);

    testWidgets('tries storing again as the app leaves the foreground', (
      tester,
    ) async {
      addTearDown(
        () => changeLifecycle(tester, [
          AppLifecycleState.inactive,
          AppLifecycleState.resumed,
        ]),
      );
      await failTwice(tester);

      changeLifecycle(tester, [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
      ]);
      await tester.pump();

      expect(store.readings, hasLength(1));
    });

    testWidgets('tries storing again as the app comes back to the '
        'foreground', (tester) async {
      // Leaves first, with nothing waiting.
      changeLifecycle(tester, [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
      ]);
      await failTwice(tester);

      changeLifecycle(tester, [
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]);
      await tester.pump();

      expect(store.readings, hasLength(1));
    });
  });
  group('watchedFreeSpace', () {
    testWidgets('checks at launch, as a save finds storage full, and as '
        'the app comes back to the foreground', (tester) async {
      final storage = StubDeviceStorage();
      final store = RecordingReadingStore()
        ..result = ReadingStoreResult.storageFull;
      watchedFreeSpace(storage, store);
      await tester.pump();
      expect(storage.calls, 1);

      final _ = await store.addReading(
        StoredReading(
          sample: HeartRateSample.measured(
            beatsPerMinute: beatsPerMinuteOf(72),
            timestamp: clock.now(),
            skinContact: SkinContact.detected,
          ),
        ),
      );
      await tester.pump();
      expect(storage.calls, 2);

      [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ].forEach(tester.binding.handleAppLifecycleStateChanged);
      await tester.pump();
      expect(storage.calls, 3);
    });
  });
}
