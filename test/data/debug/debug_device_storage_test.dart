// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:flutter_test/flutter_test.dart';
import 'package:pulselink/data/debug/debug_device_storage.dart';
import 'package:pulselink/data/debug/debug_disk_space_store.dart';

import '../../helpers/stub_device_storage.dart';

void main() {
  group('DebugDeviceStorage', () {
    late StubDeviceStorage inner;
    late DiskSpaceOverride diskSpace;
    late DebugDeviceStorage storage;

    setUp(() {
      inner = StubDeviceStorage();
      diskSpace = DiskSpaceOverride.none;
      storage = DebugDeviceStorage(inner, diskSpace: () => diskSpace);
    });

    test("passes on the phone's own free space with no override", () async {
      expect(await storage.availableBytes(), roomyBytes);
      expect(inner.calls, 1);
    });

    test('fakes 100 MB free when close to full, and none when full, '
        'without asking the phone', () async {
      diskSpace = DiskSpaceOverride.closeToFull;
      expect(await storage.availableBytes(), closeToFullBytes);

      diskSpace = DiskSpaceOverride.full;
      expect(await storage.availableBytes(), 0);
      expect(inner.calls, 0);
    });
  });
}
