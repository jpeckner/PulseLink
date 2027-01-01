// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:pulselink/blocs/live_heart_rate/live_heart_rate_cubit.dart';
import 'package:pulselink/data/strap_data_source.dart';
import 'package:pulselink/data/switchable_strap_data_source.dart';
import 'package:pulselink/domain/discovered_strap.dart';
import 'package:pulselink/domain/strap_ble_identifier.dart';

/// Switches the live heart rate to a strap the user picked. Debug and
/// profile builds use `DemoSelection` instead, which can also switch to demo
/// data.
///
/// A small first step: the connection Bloc planned for Milestone 7 takes
/// this over, with reconnecting and remembering the last strap.
class StrapSelection {
  /// `createSource` makes the source for a picked strap: a BLE strap in
  /// the app, a stub in tests.
  new({
    required this._source,
    required this._cubit,
    required this._createSource,
  });

  final SwitchableStrapDataSource _source;
  final LiveHeartRateCubit _cubit;
  final StrapDataSource Function(StrapBleIdentifier strapId) _createSource;

  /// Replaces the current source with one for [strap], then restarts the
  /// live heart rate, which shows waiting until the strap's first reading,
  /// or why it couldn't connect.
  ///
  /// Expected failures (Bluetooth off, strap unreachable) show up as the
  /// cubit's state, not as errors. This only throws if disposing the
  /// previous source fails; the strap is still switched to and started.
  Future<void> select(DiscoveredStrap strap) async {
    try {
      await _source.switchTo(_createSource(strap.id));
    } finally {
      await _cubit.restart();
    }
  }
}
