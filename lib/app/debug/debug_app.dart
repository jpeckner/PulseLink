// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:pulselink/app/app.dart';
import 'package:pulselink/app/composition.dart';
import 'package:pulselink/app/router.dart';
import 'package:pulselink/blocs/debug/demo_selection.dart';
import 'package:pulselink/blocs/debug_override/debug_override_cubit.dart';
import 'package:pulselink/blocs/strap_battery/strap_battery_cubit.dart';
import 'package:pulselink/data/debug/debug_device_storage.dart';
import 'package:pulselink/data/debug/debug_disk_space_store.dart';
import 'package:pulselink/data/debug/fake_strap_data_source.dart';
import 'package:pulselink/data/debug_override_strap_data_source.dart';
import 'package:pulselink/data/drift/debug/debug_demo_marker.dart';
import 'package:pulselink/data/drift/debug/debug_demo_readings.dart';
import 'package:pulselink/data/tracker_service.dart';
import 'package:pulselink/data/watch/debug/demo_watch.dart';
import 'package:pulselink/domain/debug/heart_rate_source.dart';
import 'package:pulselink/ui/debug/debug_override_buttons.dart';
import 'package:pulselink/ui/debug/demo_badge.dart';
import 'package:pulselink/ui/debug/demo_history_badge.dart';

/// The debug and profile app: the release app (see `releaseApp`), plus
/// debug tooling. It also starts with no strap, on real data. Long-pressing
/// the title shows the debug override buttons: the first switches between
/// demo data and real data, and the others fake strap conditions on top of
/// either. While demo data is on, the app bar, and the watch app, say so, as
/// does the History tab while its chart includes any.
///
/// `createDemoWatch` makes what labels the watch app's heart rate, where
/// there's a watch app; tests pass a fake.
///
/// Debug-only: main() uses it only when not in release mode, so release
/// builds contain neither it nor anything only it uses.
Widget debugApp(
  AppPlatform platform, {
  DemoWatch Function(TrackerService tracker) createDemoWatch = _pigeonDemoWatch,
}) {
  // Set below, once the source it switches exists. Nothing is stored before
  // then: the source starts with none, and only `demo` switches it.
  DemoSelection? demo;
  // Set as the store opens its database, which holds the demo marks.
  DemoReadings? demoReadings;
  // Demo readings are stored too, so history can be tried without a strap,
  // and marked as demo, in tables of their own, so they're never mistaken
  // for a strap's.
  // The override wraps each source as it's switched to, a strap too, before
  // its samples are stored, so what it fakes is stored and shown like real
  // data. It can also fake a full disk, above the real store, so no real
  // readings are deleted to make room.
  final overrides = DebugOverrideSettings();
  final store = DebugDiskSpaceStore(
    platform.openReadingStore(
      createMarker: (database) {
        demoReadings = DebugDemoReadings(
          database: database,
          tracker: platform.tracker,
        );
        return DebugDemoMarker(
          heartRateSource: () => demo?.state ?? HeartRateSource.strap,
        );
      },
    ),
    diskSpace: () => overrides.diskSpace,
  );
  deleteOldReadings(store, platform.tracker);
  final recorder = savingRecorder(store, platform.tracker);
  final source = recordingSource(recorder, wrap: overrides.wrap);
  // The override fakes the free space too, for the nearly full warning.
  final freeSpace = watchedFreeSpace(
    DebugDeviceStorage(
      platform.deviceStorage,
      diskSpace: () => overrides.diskSpace,
    ),
    store,
  );
  final storageWarning = startedStorageWarning(recorder, freeSpace);
  final overrideCubit = DebugOverrideCubit(
    settings: overrides,
    onDiskSpaceFreed: recorder.saveNow,
  );
  // Checks the free space as soon as what's faked changes, rather than at
  // the next periodic check. Never cancelled: like the cubit, it lives as
  // long as the app, and it never carries errors.
  overrideCubit.stream.listen((_) => freeSpace.check());
  // Before starting the source; see releaseApp.
  final batteryCubit = StrapBatteryCubit(source: source);
  final cubit = startedCubit(source);
  syncWatch(cubit, recorder, platform.watchBridge, platform.tracker);
  // Never closed: like the cubits, it lives as long as the app.
  final selection = DemoSelection(
    source: source,
    cubit: cubit,
    createStrapSource: platform.createStrapSource,
    createDemoSource: FakeStrapDataSource.new,
    // Only where there's a watch app, as for syncWatch.
    watch: platform.watchBridge == null
        ? null
        : createDemoWatch(platform.tracker),
  );
  demo = selection;
  // Never disposed: like the cubits, it lives as long as the app.
  final router = pulseLinkRouter(
    liveHeartRateCubit: cubit,
    strapBatteryCubit: batteryCubit,
    storageWarningCubit: storageWarning,
    strapScanner: platform.strapScanner,
    readingStore: store,
    appSettings: platform.appSettings,
    // Not awaited; see releaseApp.
    onStrapSelected: (strap) => unawaited(selection.select(strap)),
    appVersion: platform.appVersion,
    debugControls: DebugOverrideButtons(
      cubit: overrideCubit,
      heartRateSource: selection,
      // Not awaited, as for picking a strap. Real data means no strap until
      // one is picked, as at launch.
      onToggleDemoData: () => unawaited(selection.toggle()),
    ),
    debugBadge: DemoBadge(heartRateSource: selection),
    onTitleLongPress: overrideCubit.toggleVisibility,
    historyDebugBadge: switch (demoReadings) {
      final readings? => (state) => DemoHistoryBadge(
        demoReadings: readings,
        state: state,
      ),
      null => null,
    },
  );
  return PulseLinkApp(router: router);
}

DemoWatch _pigeonDemoWatch(TrackerService tracker) =>
    PigeonDemoWatch(tracker: tracker);
