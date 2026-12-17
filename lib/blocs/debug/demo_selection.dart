// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pulselink/blocs/live_heart_rate/live_heart_rate_cubit.dart';
import 'package:pulselink/data/strap_data_source.dart';
import 'package:pulselink/data/switchable_strap_data_source.dart';
import 'package:pulselink/data/watch/debug/demo_watch.dart';
import 'package:pulselink/domain/debug/heart_rate_source.dart';
import 'package:pulselink/domain/discovered_strap.dart';
import 'package:pulselink/domain/strap_ble_identifier.dart';

/// Debug and profile builds' strap selection: switches the live heart rate
/// to a picked strap, to demo data, or back to no strap, and holds where the
/// heart rate comes from now, for the demo badge, the debug data button and
/// the watch's label.
///
/// Debug-only, so release builds contain no way to name demo data. They use
/// `StrapSelection`, which only ever switches between straps.
///
/// The label changes on the safe side of each switch: to demo before demo
/// data starts, and back to a strap only once the demo source is gone. So
/// demo data is never labelled as a strap's; at worst, a strap's is briefly
/// labelled demo.
class DemoSelection extends Cubit<HeartRateSource> {
  /// `createStrapSource` makes the source for a picked strap, and
  /// `createDemoSource` the one for demo data. `watch` labels the watch
  /// app's heart rate too, where there's a watch app.
  new({
    required this._source,
    required this._cubit,
    required this._createStrapSource,
    required this._createDemoSource,
    this._watch,
  }) : super(HeartRateSource.strap);

  final SwitchableStrapDataSource _source;
  final LiveHeartRateCubit _cubit;
  final StrapDataSource Function(StrapBleIdentifier strapId) _createStrapSource;
  final StrapDataSource Function() _createDemoSource;
  final DemoWatch? _watch;

  /// Switches to [strap], from demo data or another strap, then restarts the
  /// live heart rate, as `StrapSelection.select` does.
  ///
  /// Only throws if disposing the previous source fails; the strap is still
  /// switched to and started.
  Future<void> select(DiscoveredStrap strap) =>
      _leaveDemo(() => _source.switchTo(_createStrapSource(strap.id)));

  /// Switches to demo data, or from it back to no strap, as at launch.
  ///
  /// Only throws if disposing the previous source fails; the switch still
  /// happens.
  Future<void> toggle() => switch (state) {
    HeartRateSource.strap => _useDemo(),
    HeartRateSource.demo => _leaveDemo(_source.clear),
  };

  Future<void> _useDemo() async {
    // Labelled first, so no demo reading goes out labelled as a strap's.
    await _label(HeartRateSource.demo);
    try {
      await _source.switchTo(_createDemoSource());
    } finally {
      await _cubit.restart();
    }
  }

  Future<void> _leaveDemo(Future<void> Function() switchSource) async {
    try {
      await switchSource();
    } finally {
      // Labelled once the demo source is gone, so nothing it sent is
      // labelled as a strap's; before restarting, which waits for the
      // strap to connect.
      await _label(HeartRateSource.strap);
      await _cubit.restart();
    }
  }

  Future<void> _label(HeartRateSource source) async {
    if (isClosed) {
      return;
    }
    emit(source);
    await _watch?.show(source);
  }
}
