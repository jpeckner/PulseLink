// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulselink/app/app.dart';
import 'package:pulselink/app/router.dart';
import 'package:pulselink/app/routes.dart';
import 'package:pulselink/blocs/live_heart_rate/live_heart_rate_cubit.dart';
import 'package:pulselink/blocs/storage_warning/storage_warning_cubit.dart';
import 'package:pulselink/blocs/strap_battery/strap_battery_cubit.dart';
import 'package:pulselink/data/reading_store.dart';
import 'package:pulselink/domain/discovered_strap.dart';
import 'package:pulselink/ui/history/history_screen.dart';
import 'package:pulselink/ui/live/live_heart_rate_screen.dart';
import 'package:pulselink/ui/picker/strap_picker_screen.dart';

import '../helpers/discovered_strap.dart';
import '../helpers/english.dart';
import '../helpers/recording_reading_store.dart';
import '../helpers/stub_app_settings.dart';
import '../helpers/stub_device_storage.dart';
import '../helpers/stub_strap_data_source.dart';
import '../helpers/stub_strap_scanner.dart';

void main() {
  group('pulseLinkRouter', () {
    late StubStrapScanner scanner;
    late List<DiscoveredStrap> selected;
    late RecordingReadingStore store;

    setUp(() {
      scanner = StubStrapScanner();
      selected = [];
      store = RecordingReadingStore();
    });

    /// Shows the app, and returns its router.
    Future<GoRouter> pumpApp(WidgetTester tester) async {
      final source = StubStrapDataSource();
      final cubit = LiveHeartRateCubit(source: source);
      final batteryCubit = StrapBatteryCubit(source: source);
      final router = pulseLinkRouter(
        liveHeartRateCubit: cubit,
        strapBatteryCubit: batteryCubit,
        storageWarningCubit: StorageWarningCubit(
          recorder: recorderFor(RecordingReadingStore()),
          lowStorage: roomyMonitor(),
        ),
        strapScanner: scanner,
        readingStore: store,
        appSettings: StubAppSettings(),
        onStrapSelected: selected.add,
        appVersion: null,
      );
      addTearDown(() {
        router.dispose();
        unawaited(cubit.close());
        unawaited(batteryCubit.close());
      });
      await tester.pumpWidget(PulseLinkApp(router: router));
      return router;
    }

    /// Lets a screen open or close. Not pumpAndSettle: the picker's progress
    /// indicators never settle.
    Future<void> settle(WidgetTester tester) async {
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    testWidgets('opens on the live screen', (tester) async {
      final router = await pumpApp(tester);

      expect(find.byType(LiveHeartRateScreen), findsOneWidget);
      expect(router.state.uri.toString(), const LiveRoute().location);
    });

    testWidgets("each typed route's location opens its screen", (tester) async {
      final router = await pumpApp(tester);

      for (final (location, screen) in [
        (const StrapPickerRoute().location, StrapPickerScreen),
        (const HistoryRoute().location, HistoryScreen),
        (const LiveRoute().location, LiveHeartRateScreen),
      ]) {
        router.go(location);
        await settle(tester);
        expect(find.byType(screen), findsOneWidget, reason: location);
      }
    });

    testWidgets('the picker returns the strap picked, and closes', (
      tester,
    ) async {
      await pumpApp(tester);
      await tester.tap(find.byTooltip(english.findStrapTooltip));
      await settle(tester);
      expect(find.byType(StrapPickerScreen), findsOneWidget);

      final strap = discoveredStrapOf('polar', 'Polar H10');
      scanner.emit(.found(strap));
      await tester.pump();
      await tester.tap(find.text('Polar H10'));
      await settle(tester);

      expect(selected, [strap]);
      expect(find.byType(StrapPickerScreen), findsNothing);
      expect(find.byType(LiveHeartRateScreen), findsOneWidget);
    });

    testWidgets('going back from the picker picks nothing, and stops the '
        'scan', (tester) async {
      await pumpApp(tester);
      await tester.tap(find.byTooltip(english.findStrapTooltip));
      await settle(tester);
      expect(scanner.isScanning, isTrue);

      await tester.pageBack();
      await settle(tester);

      expect(selected, isEmpty);
      expect(scanner.isScanning, isFalse);
      expect(find.byType(LiveHeartRateScreen), findsOneWidget);
    });

    /// Taps the tab with [label], in the tab bar.
    Future<void> tapTab(WidgetTester tester, String label) async {
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(label),
        ),
      );
      await settle(tester);
    }

    testWidgets('the tab bar switches tabs, keeping the live screen as it '
        'was', (tester) async {
      final router = await pumpApp(tester);
      final live = tester.element(find.byType(LiveHeartRateScreen));

      await tapTab(tester, english.historyTab);
      expect(find.byType(HistoryScreen), findsOneWidget);
      expect(find.text(english.noReadingsTitle), findsOneWidget);
      expect(find.text(english.disclaimer), findsOneWidget);
      // Kept, but hidden.
      expect(find.byType(LiveHeartRateScreen), findsNothing);
      expect(router.state.uri.toString(), const HistoryRoute().location);

      await tapTab(tester, english.liveTab);
      expect(find.byType(HistoryScreen), findsNothing);
      expect(tester.element(find.byType(LiveHeartRateScreen)), same(live));
      expect(router.state.uri.toString(), const LiveRoute().location);
    });

    testWidgets('the History tab reads the store only while it shows', (
      tester,
    ) async {
      await pumpApp(tester);
      expect(store.queries, isEmpty);

      await tapTab(tester, english.historyTab);
      expect(store.queries, hasLength(1));

      await tapTab(tester, english.liveTab);
      expect(await store.addAll([]), ReadingStoreResult.done);
      await settle(tester);
      expect(store.queries, hasLength(1));

      await tapTab(tester, english.historyTab);
      expect(store.queries, hasLength(2));
    });

    testWidgets('tapping the showing tab stays on it', (tester) async {
      final router = await pumpApp(tester);

      await tapTab(tester, english.liveTab);

      expect(find.byType(LiveHeartRateScreen), findsOneWidget);
      expect(router.state.uri.toString(), const LiveRoute().location);
    });

    testWidgets('the picker covers the tab bar, so it never scans behind '
        'another tab', (tester) async {
      await pumpApp(tester);
      expect(find.byType(NavigationBar), findsOneWidget);

      await tester.tap(find.byTooltip(english.findStrapTooltip));
      await settle(tester);

      expect(find.byType(StrapPickerScreen), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
    });

    testWidgets('launching from a link to an unknown path opens the live '
        'screen', (tester) async {
      tester.platformDispatcher.defaultRouteNameTestValue = '/no-such-page';
      addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);

      final router = await pumpApp(tester);
      // From the first frame, with no error page before it.
      expect(find.byType(LiveHeartRateScreen), findsOneWidget);
      await settle(tester);

      expect(find.byType(LiveHeartRateScreen), findsOneWidget);
      expect(router.state.uri.toString(), const LiveRoute().location);
    });

    testWidgets('a link to an unknown path while the app is open changes '
        'nothing', (tester) async {
      await pumpApp(tester);
      await tester.tap(find.byTooltip(english.findStrapTooltip));
      await settle(tester);

      await tester.binding.handlePushRoute('/no-such-page');
      await settle(tester);

      // The picker is still open, scanning, and returns the strap picked.
      expect(find.byType(StrapPickerScreen), findsOneWidget);
      expect(scanner.isScanning, isTrue);
      final strap = discoveredStrapOf('polar', 'Polar H10');
      scanner.emit(.found(strap));
      await tester.pump();
      await tester.tap(find.text('Polar H10'));
      await settle(tester);
      expect(selected, [strap]);
      expect(find.byType(LiveHeartRateScreen), findsOneWidget);
    });
  });
}
