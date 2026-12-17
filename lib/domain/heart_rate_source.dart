// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

/// Where the heart rate comes from. The watch app has the same cases
/// (`WatchHeartRateSource` in pigeons/watch_api.dart, and Swift's
/// `HeartRateSource`).
enum HeartRateSource {
  /// A Bluetooth heart-rate strap, or none picked yet: real data only.
  strap,

  /// Simulated demo data. Only debug and profile builds make any.
  demo,
}
