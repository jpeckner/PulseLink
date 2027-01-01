// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pulselink/data/drift/debug/debug_demo_marker.dart';
import 'package:pulselink/data/drift/drift_reading_store.dart';
import 'package:pulselink/data/drift/pulselink_database.dart';
import 'package:pulselink/data/drift/row_marker.dart';
import 'package:pulselink/data/reading_store.dart';
import 'package:pulselink/domain/debug/heart_rate_source.dart';
import 'package:pulselink/domain/heart_rate_sample.dart';
import 'package:pulselink/domain/stored_reading.dart';

import '../../../helpers/beats_per_minute.dart';
import '../../../helpers/recording_reading_store.dart';
import '../../../helpers/recording_tracker_service.dart';

final _start = DateTime.utc(2026, 12, 16, 9);

StoredReading _reading(int seconds) => StoredReading(
  sample: HeartRateSample.measured(
    beatsPerMinute: beatsPerMinuteOf(72),
    timestamp: _start.add(Duration(seconds: seconds)),
    skinContact: SkinContact.detected,
  ),
);

ConnectionEvent _event(int seconds) => ConnectionEvent(
  occurredAt: _start.add(Duration(seconds: seconds)),
  kind: ConnectionEventKind.receiving,
);

/// A marker whose mark always fails, as a database error.
class _FailingMarker implements RowMarker {
  static Future<void> _fail(PulseLinkDatabase database, int id) =>
      database.customStatement('INSERT INTO no_such_table VALUES (1)');

  @override
  RowWrite? forReading() => _fail;

  @override
  RowWrite? forConnectionEvent() => _fail;
}

void main() {
  late PulseLinkDatabase database;
  late RecordingTrackerService tracker;
  var heartRateSource = HeartRateSource.strap;

  setUp(() {
    database = PulseLinkDatabase(NativeDatabase.memory());
    tracker = RecordingTrackerService();
    heartRateSource = HeartRateSource.strap;
  });

  tearDown(() => database.close());

  DriftReadingStore storeWith(RowMarker? marker) =>
      DriftReadingStore(database: database, tracker: tracker, marker: marker);

  DriftReadingStore demoStore() =>
      storeWith(DebugDemoMarker(heartRateSource: () => heartRateSource));

  Future<List<int>> markedReadings() => database
      .customSelect('SELECT reading_id FROM demo_readings')
      .map((row) => row.read<int>('reading_id'))
      .get();

  Future<List<int>> markedEvents() => database
      .customSelect('SELECT event_id FROM demo_connection_events')
      .map((row) => row.read<int>('event_id'))
      .get();

  /// The demo tables the database has.
  Future<List<String>> demoTables() => database
      .customSelect(
        'SELECT name FROM sqlite_schema '
        "WHERE type = 'table' AND name LIKE 'demo%' ORDER BY name",
      )
      .map((row) => row.read<String>('name'))
      .get();

  Future<List<int>> readingIds() =>
      database.select(database.readings).map((row) => row.id).get();

  Future<List<int>> eventIds() =>
      database.select(database.connectionEvents).map((row) => row.id).get();

  test('marks readings and events stored while demo data is on, and only '
      'those', () async {
    final store = demoStore();
    expect(await store.addReading(_reading(0)), ReadingStoreResult.done);
    expect(await store.addConnectionEvent(_event(0)), ReadingStoreResult.done);
    heartRateSource = HeartRateSource.demo;
    expect(await store.addReading(_reading(1)), ReadingStoreResult.done);
    expect(await store.addConnectionEvent(_event(1)), ReadingStoreResult.done);

    expect(await markedReadings(), [(await readingIds()).last]);
    expect(await markedEvents(), [(await eventIds()).last]);
  });

  test('decides when the reading arrives, not when it is written, which '
      'can be after a switch to a strap', () async {
    final store = demoStore();
    heartRateSource = HeartRateSource.demo;
    final demoReading = store.pendingReading(_reading(0));
    final demoEvent = store.pendingConnectionEvent(_event(0));
    heartRateSource = HeartRateSource.strap;
    final strapReading = store.pendingReading(_reading(1));

    expect(
      await store.addAll([demoReading, demoEvent, strapReading]),
      ReadingStoreResult.done,
    );
    expect(await markedReadings(), [(await readingIds()).first]);
    expect(await markedEvents(), hasLength(1));
  });

  test('keeps the mark of a write that failed, for the next try', () async {
    final store = demoStore();
    heartRateSource = HeartRateSource.demo;
    final pending = store.pendingReading(_reading(0));
    heartRateSource = HeartRateSource.strap;
    await database.customStatement('ALTER TABLE readings RENAME TO gone');
    expect(await store.addAll([pending]), ReadingStoreResult.failed);
    await database.customStatement('ALTER TABLE gone RENAME TO readings');

    expect(await store.addAll([pending]), ReadingStoreResult.done);
    expect(await markedReadings(), hasLength(1));
  });

  test('without a marker, as in release builds, the database has no demo '
      'tables', () async {
    final store = storeWith(null);
    heartRateSource = HeartRateSource.demo;
    expect(await store.addReading(_reading(0)), ReadingStoreResult.done);
    expect(await store.addConnectionEvent(_event(0)), ReadingStoreResult.done);

    expect(await demoTables(), isEmpty);
  });

  test('creates the demo tables only once demo data is stored', () async {
    final store = demoStore();
    expect(await store.addReading(_reading(0)), ReadingStoreResult.done);
    expect(await store.addConnectionEvent(_event(0)), ReadingStoreResult.done);
    expect(await demoTables(), isEmpty);

    heartRateSource = HeartRateSource.demo;
    expect(await store.addReading(_reading(1)), ReadingStoreResult.done);
    expect(await demoTables(), ['demo_readings']);
    expect(await store.addConnectionEvent(_event(1)), ReadingStoreResult.done);
    expect(await demoTables(), ['demo_connection_events', 'demo_readings']);
  });

  test('creates the demo tables again if the transaction that created them '
      'was rolled back', () async {
    final mark = DebugDemoMarker(heartRateSource: () => HeartRateSource.demo)
        .forReading();
    // No reading has this ID, so the mark fails after creating the table.
    await expectLater(
      database.transaction(() async => await mark?.call(database, 99)),
      throwsA(isA<SqliteException>()),
    );
    expect(await demoTables(), isEmpty);

    heartRateSource = HeartRateSource.demo;
    expect(await demoStore().addReading(_reading(0)), ReadingStoreResult.done);
    expect(await markedReadings(), await readingIds());
  });

  test('stores a reading and its mark together or not at all', () async {
    final store = storeWith(_FailingMarker());

    expect(await store.addReading(_reading(0)), ReadingStoreResult.failed);
    expect(
      await store.addConnectionEvent(_event(0)),
      ReadingStoreResult.failed,
    );
    expect(await readingIds(), isEmpty);
    expect(await eventIds(), isEmpty);
    expect(tracker.errors.first.fatal, isFalse);
  });

  test('deleting old readings and events deletes their marks', () async {
    final store = demoStore();
    heartRateSource = HeartRateSource.demo;
    expect(await store.addReading(_reading(0)), ReadingStoreResult.done);
    expect(await store.addConnectionEvent(_event(0)), ReadingStoreResult.done);
    expect(await store.addReading(_reading(10)), ReadingStoreResult.done);

    expect(
      await store.deleteBefore(_start.add(const Duration(seconds: 5))),
      ReadingStoreResult.done,
    );

    expect(await markedReadings(), await readingIds());
    expect(await markedReadings(), hasLength(1));
    expect(await markedEvents(), isEmpty);
  });
}
