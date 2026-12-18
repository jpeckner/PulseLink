// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:flutter/services.dart';
import 'package:pulselink/data/device_storage.dart';
import 'package:pulselink/data/device_storage/device_storage_api.pigeon.dart';
import 'package:pulselink/data/tracker_service.dart';

/// The phone's free space through `DeviceStorageApi`: iOS's
/// `volumeAvailableCapacityForImportantUsage`, or Android's `StatFs`.
class PlatformDeviceStorage implements DeviceStorage {
  /// [api] stands in for the platform channel in tests. A failure on the
  /// channel is reported to `tracker`.
  new({required this._tracker, DeviceStorageApi? api})
    : _api = api ?? DeviceStorageApi();

  final DeviceStorageApi _api;
  final TrackerService _tracker;

  @override
  Future<int?> availableBytes() async {
    try {
      final bytes = await _api.availableBytes();
      // A negative count would be a platform bug; it says nothing about
      // the space free, so it's treated like no answer.
      return bytes != null && bytes >= 0 ? bytes : null;
    } on PlatformException catch (error, stackTrace) {
      // The native side reports a volume it can't read as null, so this
      // means the channel itself failed, such as a missing native handler.
      _tracker.logError(
        'Reading the free space failed on the platform channel',
        name: 'storage',
        error: error,
        stackTrace: stackTrace,
      );
      return null;
    }
  }
}
