// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:pulselink/data/drift/pulselink_database.dart';
import 'package:pulselink/data/drift/row_marker.dart';
import 'package:pulselink/domain/debug/heart_rate_source.dart';

/// Marks readings and connection events as demo data, in the
/// `demo_readings` and `demo_connection_events` tables, while
/// [_heartRateSource] says the heart rate is demo data. The tables aren't
/// part of [PulseLinkDatabase]'s schema: this creates them with the first
/// demo row, so a database without any doesn't have them.
///
/// Debug-only: `debugApp` gives it to the reading store, and nothing else
/// reaches it, so release builds contain no code that creates or writes
/// those tables.
class DebugDemoMarker implements RowMarker {
  /// `heartRateSource` says where what's arriving now comes from, such as
  /// `DemoSelection`'s state.
  new({required this._heartRateSource});

  final HeartRateSource Function() _heartRateSource;

  @override
  RowWrite? forReading() => switch (_heartRateSource()) {
    HeartRateSource.strap => null,
    HeartRateSource.demo => _markReading,
  };

  @override
  RowWrite? forConnectionEvent() => switch (_heartRateSource()) {
    HeartRateSource.strap => null,
    HeartRateSource.demo => _markConnectionEvent,
  };

  // Both create their table if it's missing, every time rather than once:
  // this runs in the transaction that stores the row, so a table created
  // in one that's rolled back is gone again. A mark is deleted with its
  // row, through the cascade.

  static Future<void> _markReading(PulseLinkDatabase database, int id) async {
    await database.customStatement(
      'CREATE TABLE IF NOT EXISTS demo_readings '
      '(reading_id INTEGER NOT NULL PRIMARY KEY '
      'REFERENCES readings (id) ON DELETE CASCADE)',
    );
    await database.customStatement(
      'INSERT INTO demo_readings (reading_id) VALUES (?)',
      [id],
    );
  }

  static Future<void> _markConnectionEvent(
    PulseLinkDatabase database,
    int id,
  ) async {
    await database.customStatement(
      'CREATE TABLE IF NOT EXISTS demo_connection_events '
      '(event_id INTEGER NOT NULL PRIMARY KEY '
      'REFERENCES connection_events (id) ON DELETE CASCADE)',
    );
    await database.customStatement(
      'INSERT INTO demo_connection_events (event_id) VALUES (?)',
      [id],
    );
  }
}
