// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:clock/clock.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulselink/app/composition.dart';
import 'package:pulselink/app/debug/debug_app.dart';
import 'package:pulselink/data/drift/debug/debug_demo_marker.dart';
import 'package:pulselink/data/drift/pulselink_database.dart';
import 'package:pulselink/data/drift/row_marker.dart';
import 'package:pulselink/domain/debug/heart_rate_source.dart';
import 'package:pulselink/domain/heart_rate_sample.dart';
import 'package:pulselink/domain/stored_reading.dart';
import 'package:pulselink/domain/watch_heart_rate_snapshot.dart';
import 'package:pulselink/ui/debug/demo_history_badge.dart';

import '../../helpers/app_version.dart';
import '../../helpers/beats_per_minute.dart';
import '../../helpers/discovered_strap.dart';
import '../../helpers/english.dart';
import '../../helpers/fake_demo_watch.dart';
import '../../helpers/fake_watch_bridge.dart';
import '../../helpers/recording_reading_store.dart';
import '../../helpers/recording_tracker_service.dart';
import '../../helpers/stub_app_settings.dart';
import '../../helpers/stub_device_storage.dart';
import '../../helpers/stub_strap_data_source.dart';
import '../../helpers/stub_strap_scanner.dart';

void main() {
  group('debugApp', () {
    late StubStrapScanner scanner;
    late FakeWatchBridge watch;
    late StubStrapDataSource strap;
    late FakeDemoWatch demoWatch;
    late int demoWatchesMade;
    late RecordingReadingStore store;
    late StubDeviceStorage deviceStorage;
    late List<RowMarker?> markers;
    late PulseLinkDatabase database;

    setUp(() {
      markers = [];
      // Opened only if something asks for the demo marks.
      database = PulseLinkDatabase(NativeDatabase.memory());
      scanner = StubStrapScanner();
      watch = FakeWatchBridge();
      strap = StubStrapDataSource();
      demoWatch = FakeDemoWatch();
      demoWatchesMade = 0;
      store = RecordingReadingStore();
      deviceStorage = StubDeviceStorage();
    });

    tearDown(() => database.close());

    /// [withWatchApp] false stands for a platform with no watch app, such
    /// as Android.
    Future<void> pumpDebugApp(
      WidgetTester tester, {
      bool withWatchApp = true,
    }) async {
      await tester.pumpWidget(
        debugApp(
          AppPlatform(
            strapScanner: scanner,
            appSettings: StubAppSettings(),
            watchBridge: withWatchApp ? watch : null,
            appVersion: appVersionOf('1.0.0', '2'),
            openReadingStore: ({createMarker}) {
              markers.add(createMarker?.call(database));
              return store;
            },
            deviceStorage: deviceStorage,
            tracker: RecordingTrackerService(),
            createStrapSource: (_) => strap,
          ),
          createDemoWatch: (_) {
            demoWatchesMade++;
            return demoWatch;
          },
        ),
      );
      await tester.pump();
    }

    /// Picks a strap in the picker. Fixed pumps rather than pumpAndSettle:
    /// the picker's progress indicators animate for as long as it scans.
    Future<void> pickStrap(WidgetTester tester) async {
      await tester.tap(find.byTooltip(english.findStrapTooltip));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      scanner.emit(.found(discoveredStrapOf('polar', 'Polar H10')));
      await tester.pump();
      await tester.tap(find.text('Polar H10'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    /// Lets switching away from the demo source finish. It cancels
    /// subscriptions to the demo source's broadcast streams, and Dart
    /// completes those cancels on the real event loop, which testWidgets'
    /// fake time doesn't run; in the app they finish at once.
    Future<void> settleSwitch(WidgetTester tester) async {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();
    }

    /// Shows the debug override buttons, by long-pressing the title.
    Future<void> showOverride(WidgetTester tester) async {
      await tester.longPress(find.text(english.appTitle));
      await tester.pump();
    }

    testWidgets("shows the platform's app version", (tester) async {
      await pumpDebugApp(tester);
      expect(find.text('App Version: 1.0.0 (2)'), findsOneWidget);
    });

    testWidgets('starts on real data, with no strap and no demo data', (
      tester,
    ) async {
      await pumpDebugApp(tester);

      expect(find.text(english.noStrapTitle), findsOneWidget);
      expect(find.text('Demo'), findsNothing);
      expect(find.text('Use demo data'), findsNothing);
      expect(watch.contexts.last.status, const WatchHeartRateStatus.noStrap());
      // The watch starts out labelling a strap, so there's nothing to say.
      expect(demoWatch.shown, isEmpty);
    });

    testWidgets('makes no demo label for the watch with no watch app', (
      tester,
    ) async {
      await pumpDebugApp(tester, withWatchApp: false);
      expect(demoWatchesMade, 0);
    });

    testWidgets('long-pressing the title shows the four override buttons, '
        'the data toggle first', (tester) async {
      await pumpDebugApp(tester);
      await showOverride(tester);

      final buttons = find.byType(OutlinedButton);
      expect(buttons, findsNWidgets(4));
      expect(
        find.descendant(
          of: buttons.first,
          matching: find.text('Data source: Real strap'),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Skin-contact detection'), findsOneWidget);
      expect(find.textContaining('Data override:'), findsOneWidget);
      expect(find.text('Disk space override: None'), findsOneWidget);
    });

    testWidgets('the data toggle switches to demo data, and back to no '
        'strap', (tester) async {
      await pumpDebugApp(tester);
      await showOverride(tester);

      await tester.tap(find.text('Data source: Real strap'));
      await tester.pump();
      // The demo source sends a reading a second.
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Demo'), findsOneWidget);
      expect(find.text(english.noStrapTitle), findsNothing);
      expect(find.text(english.beatsPerMinuteUnit), findsOneWidget);
      expect(find.text('Data source: Demo'), findsOneWidget);
      expect(demoWatch.shown, [HeartRateSource.demo]);
      // What's stored now is marked as demo data.
      expect(markers.single?.forReading(), isNotNull);
      expect(markers.single?.forConnectionEvent(), isNotNull);
      // Demo readings are stored, and the store's marker marks them.
      expect(store.readings, isNotEmpty);

      // Back to real data: no strap, as at launch. Disposing the demo
      // source stops its timer.
      await tester.tap(find.text('Data source: Demo'));
      await settleSwitch(tester);
      expect(find.text(english.noStrapTitle), findsOneWidget);
      expect(find.text('Demo'), findsNothing);
      expect(find.text('Data source: Real strap'), findsOneWidget);
      expect(watch.contexts.last.status, const WatchHeartRateStatus.noStrap());
      expect(demoWatch.shown, [HeartRateSource.demo, HeartRateSource.strap]);
      expect(markers.single?.forReading(), isNull);
      expect(markers.single?.forConnectionEvent(), isNull);
      expect(store.events.map((event) => event.kind), [
        ConnectionEventKind.receiving,
        ConnectionEventKind.stopped,
      ]);
    });

    testWidgets('faking a nearly full, then a full disk shows the storage '
        'banner, and tells the watch, while the heart rate carries on, and '
        'saves once it ends', (tester) async {
      await pumpDebugApp(tester);
      await pickStrap(tester);
      await showOverride(tester);
      expect(find.byType(MaterialBanner), findsNothing);

      // Close to full: a warning, though readings still save.
      await tester.tap(find.text('Disk space override: None'));
      await tester.pump();
      await tester.pump();
      expect(find.text(english.storageNearlyFullBanner), findsOneWidget);

      // Full: nothing saves, and that warning takes its place.
      await tester.tap(find.text('Disk space override: Close to full'));
      await tester.pump();
      final savedBefore = store.readings.length;
      strap.emit(
        HeartRateSample.measured(
          beatsPerMinute: beatsPerMinuteOf(72),
          timestamp: clock.now(),
          skinContact: SkinContact.detected,
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(find.text('72'), findsOneWidget);
      expect(find.textContaining('Phone storage is full'), findsOneWidget);
      expect(find.text(english.storageNearlyFullBanner), findsNothing);
      expect(store.readings, hasLength(savedBefore));
      // The watch keeps the heart rate, and says it isn't saved.
      expect(watch.contexts.last.saveStatus, ReadingsSaveStatus.notSaving);

      // Back to the real disk, which has room: the next try, 5 seconds
      // after the failure, saves the reading, and the banner goes.
      await tester.tap(find.text('Disk space override: Full'));
      await tester.pump(const Duration(seconds: 5));
      await tester.pump();
      expect(store.readings, hasLength(savedBefore + 1));
      expect(find.byType(MaterialBanner), findsNothing);
      expect(watch.contexts.last.saveStatus, ReadingsSaveStatus.saving);

      // Lets the reading go stale, so no timer outlives the test.
      await tester.pump(const Duration(seconds: 11));
    });

    testWidgets('a dismissed storage banner comes back when the disk is faked '
        'as full again, even soon after', (tester) async {
      await pumpDebugApp(tester);
      await pickStrap(tester);
      await showOverride(tester);
      Future<void> samplesFor(int seconds) async {
        for (var second = 0; second < seconds; second++) {
          strap.emit(
            HeartRateSample.measured(
              beatsPerMinute: beatsPerMinuteOf(72),
              timestamp: clock.now(),
              skinContact: SkinContact.detected,
            ),
          );
          await tester.pump(const Duration(seconds: 1));
          await tester.pump();
        }
      }

      Future<void> fakeFullDisk() async {
        await tester.tap(find.text('Disk space override: None'));
        await tester.pump();
        await tester.tap(find.text('Disk space override: Close to full'));
      }

      await fakeFullDisk();
      // Fails at once and 5 seconds later, so the next try on its own is 10
      // seconds after that.
      await samplesFor(12);
      await tester.tap(find.text('Dismiss'));
      await samplesFor(1);
      expect(find.byType(MaterialBanner), findsNothing);

      await tester.tap(find.text('Disk space override: Full'));
      await samplesFor(1);
      expect(store.readings, isNotEmpty);

      await fakeFullDisk();
      await samplesFor(1);
      expect(find.textContaining('Phone storage is full'), findsOneWidget);

      // Saves what's waiting and lets the reading go stale, so no timer
      // outlives the test.
      await tester.tap(find.text('Disk space override: Full'));
      await tester.pump(const Duration(seconds: 11));
    });

    testWidgets('opens the reading store once, with a demo marker that marks '
        'nothing on real data', (tester) async {
      await pumpDebugApp(tester);

      expect(markers.single, isA<DebugDemoMarker>());
      expect(markers.single?.forReading(), isNull);
    });

    testWidgets('the History tab has the demo label for its chart', (
      tester,
    ) async {
      await pumpDebugApp(tester);
      await tester.tap(find.text(english.historyTitle));
      await tester.pump();
      await tester.pump();

      expect(find.byType(DemoHistoryBadge), findsOneWidget);
    });

    testWidgets('picking a strap replaces demo data', (tester) async {
      await pumpDebugApp(tester);
      await showOverride(tester);
      await tester.tap(find.text('Data source: Real strap'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Demo'), findsOneWidget);

      // Picking a strap disposes the demo source, which stops its timer.
      await pickStrap(tester);
      await settleSwitch(tester);
      expect(strap.startCount, 1);
      expect(find.text('Demo'), findsNothing);
      expect(find.text(english.waitingForData), findsOneWidget);

      strap.emit(
        HeartRateSample.measured(
          beatsPerMinute: beatsPerMinuteOf(72),
          timestamp: clock.now(),
          skinContact: SkinContact.detected,
        ),
      );
      await settleSwitch(tester);
      expect(find.text('72'), findsOneWidget);
      expect(find.text('Data source: Real strap'), findsOneWidget);
      expect(demoWatch.shown, [HeartRateSource.demo, HeartRateSource.strap]);

      // Lets the reading go stale, so no timer outlives the test.
      await tester.pump(const Duration(seconds: 11));
    });
  });
}
