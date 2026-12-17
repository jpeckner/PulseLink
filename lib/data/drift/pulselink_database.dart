// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:drift/drift.dart';

part 'pulselink_database.g.dart';

// Times are stored as microseconds since the Unix epoch, in UTC: exact, and
// they sort and compare as plain integers. drift's own DateTime columns keep
// only whole seconds. Enums are stored by name, so reordering or adding
// values never changes what a stored row means.

/// One heart-rate sample: measured, with a bpm and skin contact, or
/// unavailable, with the reason. The checks make any other mix impossible.
@DataClassName('ReadingRow')
@TableIndex(name: 'readings_measured_at', columns: {#measuredAt})
class Readings extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// When it was measured, in microseconds since the epoch, UTC.
  IntColumn get measuredAt => integer()();

  /// The bpm, for a measured sample only.
  IntColumn get beatsPerMinute => integer().nullable()();

  /// A SkinContact's name, for a measured sample only.
  TextColumn get skinContact => text().nullable()();

  /// A HeartRateUnavailableReason's name, for an unavailable sample only.
  TextColumn get unavailableReason => text().nullable()();

  @override
  List<String> get customConstraints => [
    'CHECK ((beats_per_minute IS NULL) = (skin_contact IS NULL))',
    'CHECK ((beats_per_minute IS NULL) <> (unavailable_reason IS NULL))',
  ];
}

/// A measured sample's RR intervals, in the order the strap sent them.
/// Deleted with their reading.
@DataClassName('RrIntervalRow')
class RrIntervals extends Table {
  IntColumn get readingId =>
      integer().references(Readings, #id, onDelete: KeyAction.cascade)();

  /// Its place among the reading's RR intervals, from 0.
  IntColumn get position => integer()();

  IntColumn get microseconds => integer()();

  @override
  Set<Column> get primaryKey => {readingId, position};
}

/// When readings started or stopped arriving, and why.
@DataClassName('ConnectionEventRow')
@TableIndex(name: 'connection_events_occurred_at', columns: {#occurredAt})
class ConnectionEvents extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// When it happened, in microseconds since the epoch, UTC.
  IntColumn get occurredAt => integer()();

  /// A ConnectionEventKind's name.
  TextColumn get kind => text()();
}

// Demo data is marked in tables of its own, not by a column on every row,
// so nothing about demo data is part of a reading or an event. Only
// debug-only code (DebugDemoMarker, in debug/) writes to them, so in a
// release build they're always empty. A mark is deleted with its row.

/// The readings that are demo data, in debug and profile builds. Any other
/// reading is from a strap.
@DataClassName('DemoReadingRow')
class DemoReadings extends Table {
  IntColumn get readingId =>
      integer().references(Readings, #id, onDelete: KeyAction.cascade)();

  @override
  Set<Column> get primaryKey => {readingId};
}

/// The connection events for demo data, in debug and profile builds. Any
/// other event is a strap's.
@DataClassName('DemoConnectionEventRow')
class DemoConnectionEvents extends Table {
  IntColumn get eventId => integer().references(
    ConnectionEvents,
    #id,
    onDelete: KeyAction.cascade,
  )();

  @override
  Set<Column> get primaryKey => {eventId};
}

/// PulseLink's SQLite database. The app opens one, in main(); tests open
/// one in memory.
@DriftDatabase(
  tables: [
    Readings,
    RrIntervals,
    ConnectionEvents,
    DemoReadings,
    DemoConnectionEvents,
  ],
)
class PulseLinkDatabase extends _$PulseLinkDatabase {
  new(super.e);

  /// Goes up by one with every change to the tables, with a migration from
  /// the version before. drift_schemas/ keeps each version's schema, for
  /// the migration tests.
  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    beforeOpen: (details) async {
      // SQLite leaves foreign keys off unless asked, and the RR intervals'
      // cascade needs them.
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
}
