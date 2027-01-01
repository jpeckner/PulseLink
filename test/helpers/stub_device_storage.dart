// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'dart:async';

import 'package:pulselink/data/device_storage.dart';
import 'package:pulselink/data/low_storage_monitor.dart';
import 'package:pulselink/data/reading_store.dart';

/// Plenty of room: 64 GB free.
const int roomyBytes = 64 * 1000 * 1000 * 1000;

/// A phone with [bytes] free, by default plenty, counting how often it's
/// asked. Set [gate] to hold answers until it completes, and [failure] to
/// fail with it, as a bug would.
class StubDeviceStorage implements DeviceStorage {
  int? bytes = roomyBytes;
  Completer<void>? gate;
  Error? failure;

  /// How many times it was asked.
  int calls = 0;

  @override
  Future<int?> availableBytes() async {
    calls++;
    final answer = bytes;
    await gate?.future;
    if (failure case final error?) {
      throw error;
    }
    return answer;
  }
}

/// A monitor of a phone with plenty of room, never started: it never warns.
LowStorageMonitor roomyMonitor() => LowStorageMonitor(
  storage: StubDeviceStorage(),
  saves: const Stream<ReadingStoreResult>.empty(),
);
