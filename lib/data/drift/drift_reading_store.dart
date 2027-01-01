// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/isolate.dart' show DriftRemoteException;
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:pulselink/data/drift/database_key.dart';
import 'package:pulselink/data/drift/pulselink_database.dart';
import 'package:pulselink/data/drift/row_marker.dart';
import 'package:pulselink/data/reading_store.dart';
import 'package:pulselink/data/tracker_service.dart';
import 'package:pulselink/domain/average_heart_rate.dart';
import 'package:pulselink/domain/beats_per_minute.dart';
import 'package:pulselink/domain/heart_rate_history.dart';
import 'package:pulselink/domain/heart_rate_sample.dart';
import 'package:pulselink/domain/stored_reading.dart';

/// SQLite's result code for a full disk or database.
const _sqliteFull = 13;

/// ENOSPC, the system's error for a full disk, on iOS and Android alike.
const _noSpaceLeft = 28;

// Column names, for the SQL written by hand below. They're constants, so SQL
// made with them is too, and no value can get into it.

// The readings table's, as drift names them (see Readings).
const _id = 'id';
const _measuredAt = 'measured_at';
const _beatsPerMinute = 'beats_per_minute';

// Those _heartRateByMinuteSql works out on the way.
const _followsGap = 'follows_gap';
const _run = 'run';

// Those the queries return.
const _firstAt = 'first_at';
const _lastAt = 'last_at';
const _lowest = 'lowest';
const _average = 'average';
const _highest = 'highest';
const _invalid = 'invalid';

/// Deletes the oldest readings. Its variable is how many.
const _deleteOldestSql =
    'DELETE FROM readings WHERE $_id IN (SELECT $_id FROM readings '
    'ORDER BY $_measuredAt, $_id LIMIT ?)';

/// Each minute's lowest, average and highest heart rate. Its variables are
/// the longest time between readings that isn't a gap, the start and end
/// times, the highest valid heart rate, and a minute's length.
///
/// `run` goes up by one at each reading that comes after a gap, so grouping
/// by it as well as the minute splits a minute at its gaps.
const _heartRateByMinuteSql =
    '''
WITH measured AS (
  SELECT $_id, $_measuredAt, $_beatsPerMinute,
    $_measuredAt - LAG($_measuredAt) OVER (ORDER BY $_measuredAt, $_id) > ?
      AS $_followsGap
  FROM readings
  WHERE $_measuredAt >= ? AND $_measuredAt < ?
    AND $_beatsPerMinute BETWEEN 1 AND ?
), runs AS (
  SELECT $_measuredAt, $_beatsPerMinute,
    -- The first reading follows nothing, so its $_followsGap is null.
    SUM(COALESCE($_followsGap, 0)) OVER (
      ORDER BY $_measuredAt, $_id ROWS UNBOUNDED PRECEDING
    ) AS $_run
  FROM measured
)
SELECT MIN($_measuredAt) AS $_firstAt, MAX($_measuredAt) AS $_lastAt,
  MIN($_beatsPerMinute) AS $_lowest, AVG($_beatsPerMinute) AS $_average,
  MAX($_beatsPerMinute) AS $_highest
FROM runs
GROUP BY $_run, $_measuredAt / ?
ORDER BY $_firstAt''';

/// How many readings have a heart rate that isn't valid. Its variables are
/// the start and end times, and the highest valid heart rate.
const _countInvalidSql =
    'SELECT COUNT(*) AS $_invalid FROM readings '
    'WHERE $_measuredAt >= ? AND $_measuredAt < ? '
    'AND $_beatsPerMinute NOT BETWEEN 1 AND ?';

/// A [ReadingStore] in PulseLink's SQLite database, through drift.
///
/// drift runs statements on its one connection in the order they're sent,
/// so readings added without waiting are still stored in order.
class DriftReadingStore implements ReadingStore {
  /// Failures that shouldn't happen are reported to `tracker`, and storage
  /// running out noted, once for each run of the same failure, rather than
  /// once a second while readings arrive.
  ///
  /// `makeRoomBatch` is how many of the oldest readings go when the device
  /// is out of storage: an hour's worth, by default. Deleting that many has
  /// to fit in the space [PulseLinkDatabase.reserveJournalSpace] reserves.
  ///
  /// `marker`, which only debug and profile builds pass, adds rows with each
  /// reading and connection event, in the same transaction: demo marks.
  new({
    required this._database,
    required this._tracker,
    this._makeRoomBatch = 3600,
    this._marker,
  });

  final PulseLinkDatabase _database;
  final int _makeRoomBatch;
  final RowMarker? _marker;

  /// Never closed: the store, like its database, lives as long as the app.
  final _addResults = StreamController<ReadingStoreResult>.broadcast();
  final TrackerService _tracker;

  /// The demo mark of each pending write that has one, noted as it arrived.
  /// An Expando, so a write that's never stored, such as one dropped from a
  /// full queue, takes its mark with it, and the writes the store hands out
  /// don't need a field only debug builds use.
  final _marks = Expando<RowWrite>('marks');

  /// Reserving space to delete readings in, once each time the app runs, or
  /// null before the first reading is stored.
  Future<ReadingStoreResult>? _reservingSpace;

  /// Whether the next writes that don't fit may delete the oldest readings
  /// to make room. Making room sets it to false, and storing something sets
  /// it back to true, so a run of failures deletes only one batch.
  bool _canMakeRoom = true;

  /// How the last call failed, already reported, or null if it didn't.
  _Failure? _lastFailure;

  @override
  Stream<ReadingStoreResult> get addResults => _addResults.stream;

  @override
  PendingWrite pendingReading(StoredReading reading) {
    final write = PendingReading(reading);
    // Asked now, as it arrives, not when it's written, which can be much
    // later, after a switch to another source.
    if (_marker?.forReading() case final mark?) {
      _marks[write] = mark;
    }
    return write;
  }

  @override
  PendingWrite pendingConnectionEvent(ConnectionEvent event) {
    final write = PendingConnectionEvent(event);
    // Asked now, as for a reading.
    if (_marker?.forConnectionEvent() case final mark?) {
      _marks[write] = mark;
    }
    return write;
  }

  @override
  Future<ReadingStoreResult> addAll(List<PendingWrite> writes) async {
    final result = await _addAll(writes);
    _addResults.add(result);
    return result;
  }

  Future<ReadingStoreResult> _addAll(List<PendingWrite> writes) async {
    final result = await _store(writes);
    if (!result.isStorageFull || !_canMakeRoom) {
      return result;
    }
    // Deleting rows frees pages inside the database file, which SQLite
    // reuses, so writes that didn't fit can fit after some are deleted.
    // Only one batch, and no more until something is stored: if that wasn't
    // enough, deleting more won't help, and would lose the history for
    // nothing.
    _canMakeRoom = false;
    return switch (await _deleteOldest()) {
      ReadingStoreResult.done => await _store(writes),
      final failure &&
          (ReadingStoreResult.storageFull || ReadingStoreResult.failed) =>
        failure,
    };
  }

  /// Stores [writes]. Once it has, making room can be tried again, and the
  /// space that needs is reserved, the first time.
  Future<ReadingStoreResult> _store(List<PendingWrite> writes) async {
    final result = await _change('store readings', () => _insertAll(writes));
    switch (result) {
      case ReadingStoreResult.done:
        _canMakeRoom = true;
        // Ignored: the writes are stored either way, and _change has noted
        // or reported the failure. Only making room on a full disk may not
        // work.
        final _ = await (_reservingSpace ??= _change(
          'reserve space for deleting readings',
          _database.reserveJournalSpace,
        ));
      case ReadingStoreResult.storageFull || ReadingStoreResult.failed:
        break;
    }
    return result;
  }

  /// Inserts [writes], in order, in one transaction, so all or none are
  /// stored.
  Future<void> _insertAll(List<PendingWrite> writes) async {
    await _database.transaction(() async {
      for (final write in writes) {
        switch (write) {
          case PendingReading(:final reading):
            await _insert(reading, _marks[write]);
          case PendingConnectionEvent(:final event):
            await _insertEvent(event, _marks[write]);
        }
      }
    });
  }

  /// Inserts [reading], with its RR intervals and [mark], inside
  /// [_insertAll]'s transaction.
  Future<void> _insert(StoredReading reading, RowWrite? mark) async {
    final id = await _database
        .into(_database.readings)
        .insert(_readingRow(reading));
    await mark?.call(_database, id);
    final rrIntervals = switch (reading.sample) {
      MeasuredHeartRateSample(:final rrIntervals) => rrIntervals,
      UnavailableHeartRateSample() => const <Duration>[],
    };
    await _database.batch((batch) {
      batch.insertAll(_database.rrIntervals, [
        for (final (position, interval) in rrIntervals.indexed)
          RrIntervalsCompanion.insert(
            readingId: id,
            position: position,
            microseconds: interval.inMicroseconds,
          ),
      ]);
    });
  }

  /// Inserts [event], with [mark], inside [_insertAll]'s transaction.
  Future<void> _insertEvent(ConnectionEvent event, RowWrite? mark) async {
    final id = await _database
        .into(_database.connectionEvents)
        .insert(
          ConnectionEventsCompanion.insert(
            occurredAt: event.occurredAt.microsecondsSinceEpoch,
            kind: event.kind.name,
          ),
        );
    await mark?.call(_database, id);
  }

  /// Deletes the oldest [_makeRoomBatch] readings, to make room for a new
  /// one, and notes it. Returns `done` if it deleted some, `storageFull` if
  /// there were none to delete, or how deleting failed.
  Future<ReadingStoreResult> _deleteOldest() async {
    var deleted = 0;
    final result = await _change('delete the oldest readings', () async {
      // Their RR intervals, and any demo marks, go with them, through the
      // cascade.
      deleted = await _database.customUpdate(
        _deleteOldestSql,
        variables: [Variable.withInt(_makeRoomBatch)],
        updates: {_database.readings, _database.rrIntervals},
        updateKind: UpdateKind.delete,
      );
    });
    switch (result) {
      case ReadingStoreResult.done:
        if (deleted == 0) {
          return ReadingStoreResult.storageFull;
        }
        _tracker.logInfo(
          'Deleted the oldest $deleted readings to make room',
          name: 'readings',
        );
        return ReadingStoreResult.done;
      case ReadingStoreResult.storageFull || ReadingStoreResult.failed:
        return result;
    }
  }

  @override
  Future<ReadingStoreResult> deleteBefore(DateTime cutoff) =>
      _change('delete old readings', () async {
        final before = cutoff.microsecondsSinceEpoch;
        await _database.transaction(() async {
          // Their RR intervals, and any demo marks, go with them, through
          // the cascade, as do the events'.
          await (_database.delete(
            _database.readings,
          )..where((row) => row.measuredAt.isSmallerThanValue(before))).go();
          await (_database.delete(
            _database.connectionEvents,
          )..where((row) => row.occurredAt.isSmallerThanValue(before))).go();
        });
      });

  @override
  Future<ReadingStoreQuery<StoredReading>> readingsBetween({
    required DateTime from,
    required DateTime to,
  }) => _query('read readings', () async {
    final start = from.microsecondsSinceEpoch;
    final end = to.microsecondsSinceEpoch;
    final readings = _database.readings;
    final rrIntervals = _database.rrIntervals;
    final (rows, rrRows) = await _database.transaction(() async {
      final rows =
          await (_database.select(readings)
                ..where(
                  (row) =>
                      row.measuredAt.isBiggerOrEqualValue(start) &
                      row.measuredAt.isSmallerThanValue(end),
                )
                ..orderBy([
                  (row) => OrderingTerm.asc(row.measuredAt),
                  (row) => OrderingTerm.asc(row.id),
                ]))
              .get();
      final rrRows =
          await (_database.select(rrIntervals).join([
                  innerJoin(
                    readings,
                    readings.id.equalsExp(rrIntervals.readingId),
                    useColumns: false,
                  ),
                ])
                ..where(
                  readings.measuredAt.isBiggerOrEqualValue(start) &
                      readings.measuredAt.isSmallerThanValue(end),
                )
                ..orderBy([
                  OrderingTerm.asc(rrIntervals.readingId),
                  OrderingTerm.asc(rrIntervals.position),
                ]))
              .map((row) => row.readTable(rrIntervals))
              .get();
      return (rows, rrRows);
    });

    final rrByReading = <int, List<Duration>>{};
    for (final rr in rrRows) {
      (rrByReading[rr.readingId] ??= []).add(
        Duration(microseconds: rr.microseconds),
      );
    }
    final stored = [
      for (final row in rows) ?_storedReading(row, rrByReading[row.id] ?? []),
    ];
    _reportInvalid(rows.length - stored.length, 'readings');
    return stored;
  });

  @override
  Future<ReadingStoreQuery<HeartRateSpan>> heartRateByMinute({
    required DateTime from,
    required DateTime to,
  }) => _query('read the heart rate by minute', () async {
    final start = Variable.withInt(from.microsecondsSinceEpoch);
    final end = Variable.withInt(to.microsecondsSinceEpoch);
    const highest = Variable<int>(BeatsPerMinute.max);
    final (rows, invalid) = await _database.transaction(() async {
      final rows = await _database
          .customSelect(
            _heartRateByMinuteSql,
            variables: [
              Variable.withInt(readingGapThreshold.inMicroseconds),
              start,
              end,
              highest,
              Variable.withInt(Duration.microsecondsPerMinute),
            ],
          )
          .get();
      final invalid = await _database
          .customSelect(_countInvalidSql, variables: [start, end, highest])
          .map((row) => row.read<int>(_invalid))
          .getSingle();
      return (rows, invalid);
    });
    _reportInvalid(invalid, 'readings');
    return [for (final row in rows) ?_span(row)];
  });

  @override
  Future<ReadingStoreQuery<DateTime>> lastHeartRateBefore(DateTime time) =>
      _query(
        'find the heart rate before a time',
        () => _nearestHeartRate(
          (row) =>
              row.measuredAt.isSmallerThanValue(time.microsecondsSinceEpoch),
          OrderingMode.desc,
        ),
      );

  @override
  Future<ReadingStoreQuery<DateTime>> firstHeartRateFrom(DateTime time) =>
      _query(
        'find the heart rate after a time',
        () => _nearestHeartRate(
          (row) =>
              row.measuredAt.isBiggerOrEqualValue(time.microsecondsSinceEpoch),
          OrderingMode.asc,
        ),
      );

  /// When the first valid heart rate on [side], in [order] of time, was
  /// measured.
  Future<List<DateTime>> _nearestHeartRate(
    Expression<bool> Function($ReadingsTable row) side,
    OrderingMode order,
  ) =>
      (_database.select(_database.readings)
            ..where(
              (row) =>
                  side(row) &
                  row.beatsPerMinute.isBetweenValues(1, BeatsPerMinute.max),
            )
            ..orderBy([
              (row) => OrderingTerm(expression: row.measuredAt, mode: order),
            ])
            ..limit(1))
          .map((row) => _utc(row.measuredAt))
          .get();

  @override
  Future<ReadingStoreQuery<ConnectionEvent>> connectionEventsBetween({
    required DateTime from,
    required DateTime to,
  }) => _query('read connection events', () async {
    final start = from.microsecondsSinceEpoch;
    final end = to.microsecondsSinceEpoch;
    final rows =
        await (_database.select(_database.connectionEvents)
              ..where(
                (row) =>
                    row.occurredAt.isBiggerOrEqualValue(start) &
                    row.occurredAt.isSmallerThanValue(end),
              )
              ..orderBy([
                (row) => OrderingTerm.asc(row.occurredAt),
                (row) => OrderingTerm.asc(row.id),
              ]))
            .get();
    final events = [for (final row in rows) ?_connectionEvent(row)];
    _reportInvalid(rows.length - events.length, 'connection events');
    return events;
  });

  /// Runs [change], turning what the database throws into a result.
  Future<ReadingStoreResult> _change(
    String action,
    Future<void> Function() change,
  ) async {
    final failure = await _guard(action, change);
    return switch (failure) {
      null => ReadingStoreResult.done,
      _Failure.storageFull => ReadingStoreResult.storageFull,
      _Failure.other => ReadingStoreResult.failed,
    };
  }

  /// Runs [query], turning what the database throws into a result. Running
  /// out of storage can't stop a read, so any failure is a plain one.
  Future<ReadingStoreQuery<T>> _query<T>(
    String action,
    Future<List<T>> Function() query,
  ) async {
    var items = <T>[];
    final failure = await _guard(action, () async {
      items = await query();
    });
    return switch (failure) {
      null => ReadingStoreQuery<T>.loaded(items),
      _Failure.storageFull || _Failure.other => ReadingStoreQuery<T>.failed(),
    };
  }

  /// Runs [body], and returns how it failed, or null if it didn't. Catches
  /// what drift, SQLite and opening the database file can throw (see
  /// [_databaseCause]); anything else is a bug, left for the zone's error
  /// handler.
  Future<_Failure?> _guard(String action, Future<void> Function() body) async {
    // Catches every Exception, then rethrows any that isn't the database's:
    // a list of `on` clauses would repeat _databaseCause's.
    try {
      await body();
      _lastFailure = null;
      return null;
    } on Exception catch (error, stackTrace) {
      final cause = _databaseCause(error);
      if (cause == null) {
        rethrow;
      }
      return _failed(action, cause, stackTrace);
    }
  }

  /// What went wrong in the database, if [error] came from it, or null if it
  /// didn't, which means a bug.
  ///
  /// drift can wrap it more than once, so this unwraps every layer. On the
  /// app's background isolate, each error comes in a DriftRemoteException.
  /// When the disk fills up, SQLite may end the transaction itself, so
  /// drift's own rollback fails too, and a CouldNotRollBackException holds
  /// that DriftRemoteException.
  static Object? _databaseCause(Object error) => switch (error) {
    SqliteException() => error,
    DriftRemoteException(:final remoteCause) =>
      _databaseCause(remoteCause) ?? remoteCause,
    CouldNotRollBackException(:final cause) => _databaseCause(cause) ?? cause,
    // Finding or opening the database file, or getting its key, the first
    // time it's used.
    DatabaseKeyUnavailable() ||
    FileSystemException() ||
    PlatformException() ||
    MissingPluginException() => error,
    // An Object can't list its kinds: anything else isn't the database's.
    // ignore: pulselink_lints/no_catch_all_cases
    _ => null,
  };

  /// [cause] without the values of the statement that failed, which a
  /// SqliteException lists: they can be health data, such as a heart rate,
  /// which must never reach the tracker.
  static Object _withoutValues(Object cause) => switch (cause) {
    final SqliteException error => SqliteException(
      extendedResultCode: error.extendedResultCode,
      message: error.message,
      explanation: error.explanation,
      causingStatement: error.causingStatement,
      operation: error.operation,
      offset: error.offset,
    ),
    // The other causes hold no values, and an Object can't list its kinds.
    // ignore: pulselink_lints/no_catch_all_cases
    _ => cause,
  };

  _Failure _failed(String action, Object cause, StackTrace stackTrace) {
    final failure = switch (cause) {
      SqliteException(resultCode: _sqliteFull) ||
      FileSystemException(
        osError: OSError(errorCode: _noSpaceLeft),
      ) => _Failure.storageFull,
      // Anything but a full disk is a failure that shouldn't happen, and an
      // Object can't list its kinds.
      // ignore: pulselink_lints/no_catch_all_cases
      _ => _Failure.other,
    };
    if (failure == _lastFailure) {
      return failure;
    }
    _lastFailure = failure;
    switch (failure) {
      case _Failure.storageFull:
        // Expected: the caller tells the user. Noted, not reported.
        _tracker.logInfo("Couldn't $action: storage is full", name: 'readings');
      case _Failure.other:
        _tracker.logError(
          "Couldn't $action",
          name: 'readings',
          error: _withoutValues(cause),
          stackTrace: stackTrace,
        );
    }
    return failure;
  }

  /// Reports [count] stored [what] that weren't valid, and were left out.
  /// The table checks should make this impossible.
  void _reportInvalid(int count, String what) {
    if (count > 0) {
      _tracker.logError(
        'Left out $count stored $what that are not valid',
        name: 'readings',
        error: StateError('Invalid stored $what'),
      );
    }
  }

  static ReadingsCompanion _readingRow(StoredReading reading) =>
      switch (reading.sample) {
        MeasuredHeartRateSample(
          :final timestamp,
          :final beatsPerMinute,
          :final skinContact,
        ) =>
          ReadingsCompanion.insert(
            measuredAt: timestamp.microsecondsSinceEpoch,
            beatsPerMinute: Value(beatsPerMinute.value),
            skinContact: Value(skinContact.name),
          ),
        UnavailableHeartRateSample(:final timestamp, :final reason) =>
          ReadingsCompanion.insert(
            measuredAt: timestamp.microsecondsSinceEpoch,
            unavailableReason: Value(reason.name),
          ),
      };

  /// The reading [row] holds, or null if it isn't a valid one.
  static StoredReading? _storedReading(
    ReadingRow row,
    List<Duration> rrIntervals,
  ) {
    final timestamp = _utc(row.measuredAt);
    final sample = switch ((
      row.beatsPerMinute,
      row.skinContact,
      row.unavailableReason,
    )) {
      (final int bpm, final String skinContact, null) => _measured(
        timestamp: timestamp,
        beatsPerMinute: BeatsPerMinute.tryFrom(bpm),
        skinContact: SkinContact.values.asNameMap()[skinContact],
        rrIntervals: rrIntervals,
      ),
      (null, null, final String reason) => _unavailable(
        timestamp: timestamp,
        reason: HeartRateUnavailableReason.values.asNameMap()[reason],
      ),
      // Any other mix of columns isn't a valid reading. The table's checks
      // rule them out, and a record of nullable columns can't list them.
      // ignore: pulselink_lints/no_catch_all_cases
      _ => null,
    };
    if (sample == null) {
      return null;
    }
    return StoredReading(sample: sample);
  }

  static HeartRateSample? _measured({
    required DateTime timestamp,
    required BeatsPerMinute? beatsPerMinute,
    required SkinContact? skinContact,
    required List<Duration> rrIntervals,
  }) {
    if (beatsPerMinute == null || skinContact == null) {
      return null;
    }
    return HeartRateSample.measured(
      beatsPerMinute: beatsPerMinute,
      timestamp: timestamp,
      skinContact: skinContact,
      rrIntervals: rrIntervals,
    );
  }

  static HeartRateSample? _unavailable({
    required DateTime timestamp,
    required HeartRateUnavailableReason? reason,
  }) {
    if (reason == null) {
      return null;
    }
    return HeartRateSample.unavailable(timestamp: timestamp, reason: reason);
  }

  /// The span [row] holds, or null if its heart rates aren't valid, which
  /// [heartRateByMinute]'s query rules out.
  static HeartRateSpan? _span(QueryRow row) {
    final lowest = BeatsPerMinute.tryFrom(row.read<int>(_lowest));
    final average = AverageHeartRate.tryFrom(row.read<double>(_average));
    final highest = BeatsPerMinute.tryFrom(row.read<int>(_highest));
    if (lowest == null || average == null || highest == null) {
      return null;
    }
    return HeartRateSpan(
      firstAt: _utc(row.read<int>(_firstAt)),
      lastAt: _utc(row.read<int>(_lastAt)),
      lowest: lowest,
      average: average,
      highest: highest,
    );
  }

  /// The connection event [row] holds, or null if it isn't a valid one.
  static ConnectionEvent? _connectionEvent(ConnectionEventRow row) {
    final kind = ConnectionEventKind.values.asNameMap()[row.kind];
    if (kind == null) {
      return null;
    }
    return ConnectionEvent(occurredAt: _utc(row.occurredAt), kind: kind);
  }

  static DateTime _utc(int microseconds) =>
      DateTime.fromMicrosecondsSinceEpoch(microseconds, isUtc: true);
}

/// How a call to the database failed.
enum _Failure { storageFull, other }
