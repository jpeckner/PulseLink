// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:bloc/bloc.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:pulselink/app/app_bloc_observer.dart';
import 'package:pulselink/app/composition.dart';
import 'package:pulselink/app/debug/debug_app.dart';
import 'package:pulselink/app/uncaught_error_reporter.dart';
import 'package:pulselink/data/app_settings/platform_app_settings.dart';
import 'package:pulselink/data/app_version/platform_app_version_source.dart';
import 'package:pulselink/data/ble/ble_strap_data_source.dart';
import 'package:pulselink/data/ble/ble_strap_scanner.dart';
import 'package:pulselink/data/device_storage/platform_device_storage.dart';
import 'package:pulselink/data/drift/database_key.dart';
import 'package:pulselink/data/drift/drift_reading_store.dart';
import 'package:pulselink/data/drift/encrypted_database.dart';
import 'package:pulselink/data/drift/pulselink_database.dart';
import 'package:pulselink/data/secret_store/platform_secret_store.dart';
import 'package:pulselink/data/tracker_service.dart';
import 'package:pulselink/data/watch/pigeon_watch_bridge.dart';
import 'package:pulselink/data/watch_bridge.dart';
import 'package:pulselink/domain/app_version.dart';

/// The composition root: gathers what the app needs from the platform, and
/// builds the release app or, in debug and profile builds, the debug one
/// (see lib/app/composition.dart). Dependencies reach the widgets through
/// constructors, so a missing one is a compile error, not a runtime lookup
/// failure.
Future<void> main() async {
  // The app's only tracker: everything that reports errors gets this one.
  const tracker = TrackerService();
  // First, so errors that nothing else catches, from anything below, are
  // logged rather than only printed.
  const UncaughtErrorReporter(tracker: tracker).install();
  // Before anything below reaches the platform: WatchSync sends its first
  // snapshot through a platform channel as soon as it starts, before runApp.
  WidgetsFlutterBinding.ensureInitialized();
  Bloc.observer = const AppBlocObserver(tracker: tracker);
  // Read once, before the first frame, so the live screen never has to wait
  // for it. It's a quick read of the app's own bundle or package. read()
  // turns a channel failure into no version, which the screen leaves out.
  AppVersion? appVersion;
  try {
    appVersion = await PlatformAppVersionSource(tracker: tracker).read();
  } finally {
    // In a finally, so a bug in reading the version, such as a TypeError
    // from the plugin, can't keep the app from starting. That error still
    // leaves main() afterwards, for UncaughtErrorReporter to report.
    _startApp(tracker, appVersion);
  }
}

/// Builds the release app or, in debug and profile builds, the debug one,
/// and runs it.
void _startApp(TrackerService tracker, AppVersion? appVersion) {
  final platform = AppPlatform(
    strapScanner: BleStrapScanner(),
    appSettings: PlatformAppSettings(tracker: tracker),
    watchBridge: _watchBridge(tracker),
    createStrapSource: (strapId) =>
        BleStrapDataSource(strapId: strapId, tracker: tracker),
    appVersion: appVersion,
    openReadingStore: ({createMarker}) {
      // Encrypted, with its key in the Keychain or Keystore, in the app's
      // private Application Support folder (docs/security.md). Each build
      // has its own bundle ID, so its own database and key. It opens on
      // first use, on a background isolate, so a failure to open comes back
      // as the store's typed result.
      final database = PulseLinkDatabase(
        EncryptedDatabase(
          keys: DatabaseKeys(
            secrets: PlatformSecretStore(tracker: tracker),
            databasePath: pulseLinkDatabasePath,
            tracker: tracker,
          ),
        ),
      );
      return DriftReadingStore(
        database: database,
        tracker: tracker,
        marker: createMarker?.call(database),
      );
    },
    deviceStorage: PlatformDeviceStorage(tracker: tracker),
    tracker: tracker,
  );
  if (kReleaseMode) {
    runApp(releaseApp(platform));
  } else {
    // Debug and profile builds only. kReleaseMode is a compile-time constant,
    // so release builds contain neither this branch nor anything only it
    // uses: no demo data and no debug override.
    runApp(debugApp(platform));
  }
}

/// The platform's watch app, if it has one. `WatchSync` works with any
/// `WatchBridge`, so supporting another wearable means giving its
/// platform's case a bridge here.
WatchBridge? _watchBridge(TrackerService tracker) =>
    switch (defaultTargetPlatform) {
      TargetPlatform.iOS => PigeonWatchBridge(tracker: tracker),
      // No watch app to sync with yet. Wear OS would go in the Android case.
      TargetPlatform.android ||
      TargetPlatform.fuchsia ||
      TargetPlatform.linux ||
      TargetPlatform.macOS ||
      TargetPlatform.windows => null,
    };
