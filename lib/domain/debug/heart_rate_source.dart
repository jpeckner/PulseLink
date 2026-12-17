// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

/// Where the heart rate comes from, in debug and profile builds: a strap, or
/// the demo data they can switch to.
///
/// Debug-only, so release builds contain no way to name demo data: there,
/// the heart rate only ever comes from a strap. The watch has the same
/// cases (`DemoWatchHeartRateSource` in pigeons/demo_watch_api.dart, and
/// Swift's `HeartRateSource`, which only debug and profile builds compile).
enum HeartRateSource {
  /// A Bluetooth heart-rate strap, or none picked yet: real data only.
  strap,

  /// Simulated demo data.
  demo,
}
