// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'dart:io';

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

/// PulseLink's SQLite database. The app opens one, in main(); tests open
/// one in memory.
@DriftDatabase(tables: [Readings, RrIntervals, ConnectionEvents])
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
      // Keeps the rollback journal's file between transactions rather than
      // deleting it. On a full disk SQLite couldn't create it again, and
      // would say it can't open the database file, not that the disk is
      // full. It also keeps the space reserveJournalSpace gives it.
      await customStatement('PRAGMA journal_mode = PERSIST');
    },
  );

  /// How big [reserveJournalSpace] makes the journal: 1 MB. Deleting an hour
  /// of readings with four RR intervals each, as at 240 bpm, needs about
  /// 600 KB.
  static const int _reservedJournalBytes = 1024 * 1024;

  /// Grows the rollback journal's file to 1 MB, if it's smaller, so old
  /// readings can be deleted even once the disk is full.
  ///
  /// SQLite copies each page to the journal before changing it, so deleting
  /// needs space too. The file never shrinks (see [migration]), so once it's
  /// this big, a transaction that needs no more of it than this fits.
  ///
  /// SQLite has no setting for this, so it adds zeros to the end of the
  /// file, between transactions. SQLite ignores what's past the end of its
  /// own records, as it does what earlier transactions leave there. Doing it
  /// through SQL instead would grow the database file too, and on a nearly
  /// full iPhone, undoing that can fail, which leaves the database unusable
  /// until there's space.
  ///
  /// Call it once something has been written, which creates the journal.
  /// Throws a [FileSystemException] if there's no room, leaving the journal
  /// as big as it could get.
  Future<void> reserveJournalSpace() => exclusively(() async {
    final path = await customSelect(
      "SELECT file FROM pragma_database_list WHERE name = 'main'",
    ).map((row) => row.read<String>('file')).getSingle();
    final journal = File('$path-journal');
    // A database in memory has no path, and no journal file.
    if (path.isEmpty || !journal.existsSync()) {
      return;
    }
    final missing = _reservedJournalBytes - journal.lengthSync();
    if (missing <= 0) {
      return;
    }
    final file = await journal.open(mode: FileMode.writeOnlyAppend);
    try {
      await file.writeFrom(Uint8List(missing));
      await file.flush();
    } finally {
      await file.close();
    }
  });
}
