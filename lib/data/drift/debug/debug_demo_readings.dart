// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:drift/drift.dart';
import 'package:pulselink/data/drift/pulselink_database.dart';
import 'package:pulselink/data/tracker_service.dart';

/// Whether what the history shows includes demo data.
///
/// Debug-only, like `DebugDemoMarker`, which writes the marks this reads.
abstract interface class DemoReadings {
  /// Whether any heart rate measured from [from] up to but not including
  /// [to] is demo data.
  ///
  /// True if that can't be read, and reported: a strap's readings labelled
  /// as demo data do less harm than the other way around.
  Future<bool> anyBetween({required DateTime from, required DateTime to});
}

/// [DemoReadings] from the marks `DebugDemoMarker` stores in [_database].
class DebugDemoReadings implements DemoReadings {
  new({required this._database, required this._tracker});

  final PulseLinkDatabase _database;
  final TrackerService _tracker;

  @override
  Future<bool> anyBetween({
    required DateTime from,
    required DateTime to,
  }) async {
    try {
      // The table only exists once demo data has been stored.
      final tables = await _database
          .customSelect(
            'SELECT name FROM sqlite_schema '
            "WHERE type = 'table' AND name = 'demo_readings'",
          )
          .get();
      if (tables.isEmpty) {
        return false;
      }
      // Readings with no heart rate aren't drawn, so they don't count.
      final found = await _database
          .customSelect(
            'SELECT demo_readings.reading_id FROM demo_readings '
            'JOIN readings ON readings.id = demo_readings.reading_id '
            'WHERE readings.measured_at >= ? AND readings.measured_at < ? '
            'AND readings.beats_per_minute IS NOT NULL LIMIT 1',
            variables: [
              Variable.withInt(from.microsecondsSinceEpoch),
              Variable.withInt(to.microsecondsSinceEpoch),
            ],
          )
          .get();
      return found.isNotEmpty;
    } on Exception catch (error, stackTrace) {
      // Every way the database can fail, which are many (see
      // DriftReadingStore), and all mean the same here. The error holds no
      // heart rate: the queries' only values are times.
      _tracker.logError(
        "Couldn't tell whether the history includes demo data",
        name: 'readings',
        error: error,
        stackTrace: stackTrace,
      );
      return true;
    }
  }
}
