// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/data/device_storage/device_storage_api.pigeon.dart',
    dartPackageName: 'pulselink',
    swiftOut: 'ios/Runner/Pigeon/DeviceStorageApi.pigeon.swift',
    // ble_api.dart's generated code already declares the error class, and
    // both files are compiled into the same module.
    swiftOptions: SwiftOptions(includeErrorClass: false),
    kotlinOut:
        'android/app/src/main/kotlin/com/jpeckner/pulselink/pigeon/DeviceStorageApi.pigeon.kt',
    kotlinOptions: KotlinOptions(
      package: 'com.jpeckner.pulselink.pigeon',
      includeErrorClass: false,
    ),
  ),
)
@HostApi()
abstract class DeviceStorageApi {
  /// How many bytes are free on the volume holding the app's database, for
  /// saving what the user asked for: iOS's
  /// `volumeAvailableCapacityForImportantUsage`, which counts space the
  /// system would free for it, and Android's `StatFs.availableBytes`. Null
  /// if the platform couldn't say.
  int? availableBytes();
}
