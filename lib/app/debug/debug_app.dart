// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:pulselink/app/app.dart';
import 'package:pulselink/app/composition.dart';
import 'package:pulselink/blocs/debug/demo_selection.dart';
import 'package:pulselink/blocs/debug_override/debug_override_cubit.dart';
import 'package:pulselink/blocs/strap_battery/strap_battery_cubit.dart';
import 'package:pulselink/data/debug/fake_strap_data_source.dart';
import 'package:pulselink/data/debug_override_strap_data_source.dart';
import 'package:pulselink/data/drift/debug/debug_demo_marker.dart';
import 'package:pulselink/data/switchable_strap_data_source.dart';
import 'package:pulselink/data/tracker_service.dart';
import 'package:pulselink/data/watch/debug/demo_watch.dart';
import 'package:pulselink/ui/debug/debug_override_buttons.dart';
import 'package:pulselink/ui/debug/demo_badge.dart';

/// The debug and profile app: the release app (see `releaseApp`), plus
/// debug tooling. It also starts with no strap, on real data. Long-pressing
/// the title shows the debug override buttons: the first switches between
/// demo data and real data, and the others fake strap conditions on top of
/// either. While demo data is on, the app bar, and the watch app, say so.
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
  final source = SwitchableStrapDataSource.empty();
  // The override wraps the switchable source, so it works on a strap too.
  final overrideSource = DebugOverrideStrapDataSource(source);
  final overrideCubit = DebugOverrideCubit(source: overrideSource);
  // Before starting the source; see releaseApp.
  final batteryCubit = StrapBatteryCubit(source: overrideSource);
  final cubit = startedCubit(overrideSource);
  syncWatch(cubit, platform.watchBridge, platform.tracker);
  // Never closed: like the cubits, it lives as long as the app.
  final demo = DemoSelection(
    source: source,
    cubit: cubit,
    createStrapSource: platform.createStrapSource,
    createDemoSource: FakeStrapDataSource.new,
    // Only where there's a watch app, as for syncWatch.
    watch: platform.watchBridge == null
        ? null
        : createDemoWatch(platform.tracker),
  );
  // Marks what's stored while demo data is on, in tables of its own, so
  // demo data is never mistaken for a strap's.
  final store = platform.openReadingStore(
    marker: DebugDemoMarker(heartRateSource: () => demo.state),
  );
  deleteOldReadings(store, platform.tracker);
  return PulseLinkApp(
    liveHeartRateCubit: cubit,
    strapBatteryCubit: batteryCubit,
    strapScanner: platform.strapScanner,
    appSettings: platform.appSettings,
    // Not awaited; see releaseApp.
    onStrapSelected: (strap) => unawaited(demo.select(strap)),
    appVersion: platform.appVersion,
    debugControls: DebugOverrideButtons(
      cubit: overrideCubit,
      heartRateSource: demo,
      // Not awaited, as for picking a strap. Real data means no strap until
      // one is picked, as at launch.
      onToggleDemoData: () => unawaited(demo.toggle()),
    ),
    debugBadge: DemoBadge(heartRateSource: demo),
    onTitleLongPress: overrideCubit.toggleVisibility,
  );
}

DemoWatch _pigeonDemoWatch(TrackerService tracker) =>
    PigeonDemoWatch(tracker: tracker);
