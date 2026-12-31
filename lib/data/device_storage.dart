// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

/// How much space the phone has free for the app's database. Everything
/// above the data layer depends only on this, so tests can fake it.
abstract interface class DeviceStorage {
  /// The bytes free on the volume holding the database, for saving what
  /// the user asked for. Null if the platform couldn't say. Never fails.
  Future<int?> availableBytes();
}
