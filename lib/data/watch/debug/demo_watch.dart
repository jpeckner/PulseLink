// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:flutter/services.dart';
import 'package:pulselink/data/tracker_service.dart';
import 'package:pulselink/data/watch/debug/demo_watch_api.pigeon.dart';
import 'package:pulselink/domain/debug/heart_rate_source.dart';

/// Tells the watch app where the phone's heart rate comes from, so it can
/// label demo data as the phone does.
///
/// Debug-only, like everything about demo data: release builds send the
/// watch no source at all, since theirs is always a strap.
abstract interface class DemoWatch {
  /// Labels what the watch shows with [source], from now on. Never throws
  /// for a platform channel failure: that's reported, and the label stays
  /// as it was.
  Future<void> show(HeartRateSource source);
}

/// A [DemoWatch] backed by the iPhone's WatchConnectivity code, through the
/// Pigeon contract in pigeons/demo_watch_api.dart. iOS only, like the watch
/// app.
class PigeonDemoWatch implements DemoWatch {
  /// A platform channel failure is reported to `tracker`. `api` stands in
  /// for the platform channel in tests.
  new({required this._tracker, DemoWatchApi? api})
    : _api = api ?? DemoWatchApi();

  final TrackerService _tracker;
  final DemoWatchApi _api;

  @override
  Future<void> show(HeartRateSource source) async {
    try {
      await _api.showHeartRateSource(switch (source) {
        HeartRateSource.strap => DemoWatchHeartRateSource.strap,
        HeartRateSource.demo => DemoWatchHeartRateSource.demo,
      });
    } on PlatformException catch (error, stackTrace) {
      // Shouldn't happen: debugApp only makes one on iOS, which always
      // registers the handler in debug and profile builds. Only the watch's
      // label is lost.
      _tracker.logError(
        "Couldn't tell the watch where the heart rate comes from",
        name: 'watch',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }
}
