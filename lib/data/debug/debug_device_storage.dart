// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:pulselink/data/debug/debug_disk_space_store.dart';
import 'package:pulselink/data/device_storage.dart';

/// Debug and profile builds only. Wraps the phone's [DeviceStorage], and
/// fakes the free space `diskSpace` says: [closeToFullBytes] when close to
/// full, none when full, so the nearly full warning can be tried by hand.
class DebugDeviceStorage implements DeviceStorage {
  /// `diskSpace` says what to fake now, such as the debug override's
  /// setting.
  new(this._inner, {required this._diskSpace});

  final DeviceStorage _inner;
  final DiskSpaceOverride Function() _diskSpace;

  @override
  Future<int?> availableBytes() async => switch (_diskSpace()) {
    DiskSpaceOverride.none => await _inner.availableBytes(),
    DiskSpaceOverride.closeToFull => closeToFullBytes,
    DiskSpaceOverride.full => 0,
  };
}
