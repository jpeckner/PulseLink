// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:pulselink/app/app.dart';
import 'package:pulselink/app/router.dart';
import 'package:pulselink/blocs/live_heart_rate/live_heart_rate_cubit.dart';
import 'package:pulselink/blocs/live_heart_rate/strap_selection.dart';
import 'package:pulselink/blocs/storage_warning/storage_warning_cubit.dart';
import 'package:pulselink/blocs/strap_battery/strap_battery_cubit.dart';
import 'package:pulselink/blocs/watch_sync/watch_sync.dart';
import 'package:pulselink/data/app_settings.dart';
import 'package:pulselink/data/device_storage.dart';
import 'package:pulselink/data/drift/pulselink_database.dart';
import 'package:pulselink/data/drift/row_marker.dart';
import 'package:pulselink/data/low_storage_monitor.dart';
import 'package:pulselink/data/reading_recorder.dart';
import 'package:pulselink/data/reading_retention.dart';
import 'package:pulselink/data/reading_store.dart';
import 'package:pulselink/data/strap_data_source.dart';
import 'package:pulselink/data/strap_scanner.dart';
import 'package:pulselink/data/switchable_strap_data_source.dart';
import 'package:pulselink/data/tracker_service.dart';
import 'package:pulselink/data/watch_bridge.dart';
import 'package:pulselink/domain/app_version.dart';
import 'package:pulselink/domain/strap_ble_identifier.dart';

/// What the app needs from the platform, and the app's tracker. main()
/// passes the real ones; tests pass stubs.
class AppPlatform {
  const new({
    required this.strapScanner,
    required this.appSettings,
    required this.watchBridge,
    required this.createStrapSource,
    required this.appVersion,
    required this.openReadingStore,
    required this.deviceStorage,
    required this.tracker,
  });

  /// Used by the strap picker, which scans only while it's open.
  final StrapScanner strapScanner;

  /// Opened from the screens when Bluetooth permission is denied.
  final AppSettings appSettings;

  /// The platform's watch app, if it has one; null where there's none.
  final WatchBridge? watchBridge;

  /// Makes the source for a picked strap: main() passes one that connects
  /// to a BLE strap; tests pass a stub.
  final StrapDataSource Function(StrapBleIdentifier strapId) createStrapSource;

  /// The installed app's version, read once at launch; null if the platform
  /// couldn't say.
  final AppVersion? appVersion;

  /// Opens the store where every reading is kept, on the device. Called
  /// once, by `releaseApp` with no marker, or by `debugApp` with one that
  /// marks demo data, so only debug code ever writes demo marks.
  ///
  /// `createMarker` is given the store's database, so debug code can read
  /// its marks back too. It's called before the store is returned.
  final ReadingStore Function({
    RowMarker Function(PulseLinkDatabase database)? createMarker,
  })
  openReadingStore;

  /// The phone's free space, for warning before it's too full to save
  /// readings.
  final DeviceStorage deviceStorage;

  /// The app's one tracker, which main() creates, for what the app itself
  /// creates and that reports to it, such as `WatchSync`.
  final TrackerService tracker;
}

/// The release app: heart rate only from a strap the user picks, never
/// simulated or debug data. It starts with no strap, and asks for one.
///
/// Debug and profile builds use `debugApp` (lib/app/debug/debug_app.dart)
/// instead, which adds demo data and the debug override.
Widget releaseApp(AppPlatform platform) {
  // No marker: release builds store only a strap's readings, and have no
  // way to mark any as demo data.
  final store = platform.openReadingStore();
  deleteOldReadings(store, platform.tracker);
  final recorder = savingRecorder(store, platform.tracker);
  final source = recordingSource(recorder);
  final storageWarning = startedStorageWarning(
    recorder,
    watchedFreeSpace(platform.deviceStorage, store),
  );
  // Created before starting the source, which reports its battery level as
  // it starts; a broadcast stream doesn't replay it to later listeners.
  final batteryCubit = StrapBatteryCubit(source: source);
  final cubit = startedCubit(source);
  syncWatch(cubit, recorder, platform.watchBridge, platform.tracker);
  final selection = StrapSelection(
    source: source,
    cubit: cubit,
    createSource: platform.createStrapSource,
  );
  // Never disposed: like the cubits, it lives as long as the app.
  final router = pulseLinkRouter(
    liveHeartRateCubit: cubit,
    strapBatteryCubit: batteryCubit,
    storageWarningCubit: storageWarning,
    strapScanner: platform.strapScanner,
    readingStore: store,
    appSettings: platform.appSettings,
    // Not awaited: the screen shows how connecting goes through the cubit's
    // state. select() only throws if disposing the previous source fails;
    // that's left for the zone's error handler, and the strap is still
    // connected to.
    onStrapSelected: (strap) => unawaited(selection.select(strap)),
    appVersion: platform.appVersion,
  );
  return PulseLinkApp(router: router);
}

/// Stores samples in [store], noting how storing goes to [tracker]. It lives
/// as long as the app.
///
/// What can't be stored waits in memory. Storing it is tried again as the
/// app leaves the foreground, while it still can, and as it comes back,
/// after a fix such as freeing space.
ReadingRecorder savingRecorder(ReadingStore store, TrackerService tracker) {
  final recorder = ReadingRecorder(store: store, tracker: tracker);
  // Never disposed: like the recorder, it lives as long as the app.
  AppLifecycleListener(onHide: recorder.saveNow, onResume: recorder.saveNow);
  return recorder;
}

/// No source yet, storing every sample from the sources it switches to
/// through [recorder]. [wrap], if given, wraps each of those sources first.
/// It lives as long as the app.
SwitchableStrapDataSource recordingSource(
  ReadingRecorder recorder, {
  StrapDataSource Function(StrapDataSource source)? wrap,
}) => SwitchableStrapDataSource.empty(recorder: recorder, wrap: wrap);

/// Checks the free space now, as [store]'s saves call for, and as the app
/// comes back to the foreground. Never closed: it lives as long as the app.
LowStorageMonitor watchedFreeSpace(DeviceStorage storage, ReadingStore store) {
  final monitor = LowStorageMonitor(storage: storage, saves: store.addResults)
    ..start();
  // Never disposed: like the monitor, it lives as long as the app.
  AppLifecycleListener(onResume: monitor.check);
  return monitor;
}

/// What the storage banner says, following [recorder] and [lowStorage].
/// Never closed: like the recorder, it lives as long as the app.
StorageWarningCubit startedStorageWarning(
  ReadingRecorder recorder,
  LowStorageMonitor lowStorage,
) => StorageWarningCubit(recorder: recorder, lowStorage: lowStorage)..start();

/// A cubit for [source], started. These live as long as the app.
LiveHeartRateCubit startedCubit(StrapDataSource source) {
  final cubit = LiveHeartRateCubit(source: source);
  // Not awaited: runApp shouldn't wait for the source. start() doesn't need
  // watching here: a source that can't start (Bluetooth off, permission
  // denied, no strap picked) reports it as a typed result, which the cubit
  // turns into a state the screen shows. start() only throws on a bug in a
  // source; that's left uncaught for the zone's error handler to report.
  unawaited(cubit.start());
  return cubit;
}

/// Keeps the platform's watch app, if it has one, showing what [cubit]
/// shows, and notes how delivery goes to [tracker]. Never closed: like the
/// cubits, it lives as long as the app.
void syncWatch(
  LiveHeartRateCubit cubit,
  ReadingRecorder recorder,
  WatchBridge? bridge,
  TrackerService tracker,
) {
  if (bridge case final watch?) {
    WatchSync(
      heartRate: cubit,
      recorder: recorder,
      bridge: watch,
      tracker: tracker,
    ).start();
  }
}

/// Deletes the readings in [store] once they're 30 days old, as new ones
/// are stored, noting how it goes to [tracker]. Never stopped: like the
/// store, it lives as long as the app.
void deleteOldReadings(ReadingStore store, TrackerService tracker) {
  ReadingRetention(store: store, tracker: tracker).start();
}
