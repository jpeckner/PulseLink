// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

// Debug and profile builds only: the contract for telling the iPhone's
// WatchConnectivity code whether the heart rate is demo data, so the watch
// can label it. Pigeon generates the Dart and Swift sides from this file.
// Regenerate with tool/regenerate.sh.
//
// Release builds contain neither side. The Dart goes in a debug/ folder,
// which only `debugApp` reaches. tool/pigeon.sh wraps the Swift in
// `#if DEMO_DATA`, which only the Debug and Profile configurations define.
// The pre-merge checks look for both in the release binaries.
//
// There's no Kotlin side: there's no watch app on Android.

import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/data/watch/debug/demo_watch_api.pigeon.dart',
    dartPackageName: 'pulselink',
    swiftOut: 'ios/Runner/Pigeon/DemoWatchApi.pigeon.swift',
    swiftOptions: SwiftOptions(
      // As in watch_api.dart: keeps this file's generated helpers apart from
      // the other Pigeon files', and reuses BleApi.pigeon.swift's
      // PigeonError.
      fileSpecificClassNameComponent: 'DemoWatch',
      includeErrorClass: false,
    ),
  ),
)
/// Where the phone's heart rate comes from.
enum DemoWatchHeartRateSource {
  /// A Bluetooth heart-rate strap, or none picked yet.
  strap,

  /// The app's demo data.
  demo,
}

@HostApi()
abstract class DemoWatchApi {
  /// Labels what the watch shows with [source], from now on. The iPhone
  /// sends the watch the last snapshot again, relabelled, without its
  /// reading, which came from the other source.
  void showHeartRateSource(DemoWatchHeartRateSource source);
}
