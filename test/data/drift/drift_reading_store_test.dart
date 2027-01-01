// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pulselink/data/drift/drift_reading_store.dart';
import 'package:pulselink/data/drift/pulselink_database.dart';
import 'package:pulselink/data/reading_store.dart';
import 'package:pulselink/domain/heart_rate_history.dart';
import 'package:pulselink/domain/heart_rate_sample.dart';
import 'package:pulselink/domain/stored_reading.dart';

import '../../helpers/average_heart_rate.dart';
import '../../helpers/beats_per_minute.dart';
import '../../helpers/recording_reading_store.dart';
import '../../helpers/recording_tracker_service.dart';

final _start = DateTime.utc(2026, 12, 16, 9);

DateTime _at(int seconds) => _start.add(Duration(seconds: seconds));

StoredReading _measured(
  int seconds, {
  int bpm = 72,
  List<Duration> rrIntervals = const [],
}) => StoredReading(
  sample: HeartRateSample.measured(
    beatsPerMinute: beatsPerMinuteOf(bpm),
    timestamp: _at(seconds),
    skinContact: SkinContact.detected,
    rrIntervals: rrIntervals,
  ),
);

StoredReading _unavailable(int seconds) => StoredReading(
  sample: HeartRateSample.unavailable(
    timestamp: _at(seconds),
    reason: HeartRateUnavailableReason.noSkinContact,
  ),
);

ConnectionEvent _event(int seconds, ConnectionEventKind kind) =>
    ConnectionEvent(occurredAt: _at(seconds), kind: kind);

List<T> _loaded<T>(ReadingStoreQuery<T> query) => switch (query) {
  ReadingStoreLoaded(:final items) => items,
  ReadingStoreQueryFailed() => fail('The query failed'),
};

void main() {
  // Several tests open a second database, each on its own executor, which
  // is safe; drift warns about it all the same.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late PulseLinkDatabase database;
  late RecordingTrackerService tracker;
  late DriftReadingStore store;

  setUp(() {
    database = PulseLinkDatabase(NativeDatabase.memory());
    tracker = RecordingTrackerService();
    store = DriftReadingStore(database: database, tracker: tracker);
  });

  tearDown(() => database.close());

  Future<void> addReading(StoredReading reading) async =>
      expect(await store.addReading(reading), ReadingStoreResult.done);

  Future<void> addEvent(ConnectionEvent event) async =>
      expect(await store.addConnectionEvent(event), ReadingStoreResult.done);

  Future<List<StoredReading>> allReadings() async =>
      _loaded(await store.readingsBetween(from: _at(-3600), to: _at(3600)));

  Future<List<ConnectionEvent>> allEvents() async => _loaded(
    await store.connectionEventsBetween(from: _at(-3600), to: _at(3600)),
  );

  group('addAll', () {
    test('stores readings and events in one go, in order, and reports one '
        'result', () async {
      final results = <ReadingStoreResult>[];
      final subscription = store.addResults.listen(results.add);
      addTearDown(subscription.cancel);
      const rr = [Duration(milliseconds: 810)];

      expect(
        await store.addAll([
          store.pendingConnectionEvent(
            _event(0, ConnectionEventKind.receiving),
          ),
          store.pendingReading(_measured(0, rrIntervals: rr)),
          store.pendingReading(_unavailable(1)),
          store.pendingConnectionEvent(_event(2, ConnectionEventKind.lost)),
        ]),
        ReadingStoreResult.done,
      );
      await pumpEventQueue();

      expect(await allReadings(), [
        _measured(0, rrIntervals: rr),
        _unavailable(1),
      ]);
      expect(await allEvents(), [
        _event(0, ConnectionEventKind.receiving),
        _event(2, ConnectionEventKind.lost),
      ]);
      expect(results, [ReadingStoreResult.done]);
    });

    test('stores all or none', () async {
      await database.customStatement('DROP TABLE connection_events');

      expect(
        await store.addAll([
          store.pendingReading(_measured(0)),
          store.pendingConnectionEvent(_event(0, ConnectionEventKind.lost)),
        ]),
        ReadingStoreResult.failed,
      );
      expect(await allReadings(), isEmpty);
    });
  });

  group('the heart rates either side of a time', () {
    Future<List<DateTime>> lastBefore(int seconds) async =>
        _loaded(await store.lastHeartRateBefore(_at(seconds)));
    Future<List<DateTime>> firstFrom(int seconds) async =>
        _loaded(await store.firstHeartRateFrom(_at(seconds)));

    test('are the nearest, whatever order they were stored in, and one at '
        'that time comes after it', () async {
      for (final seconds in [30, 10, 40, 20]) {
        await addReading(_measured(seconds));
      }

      expect(await lastBefore(30), [_at(20)]);
      expect(await firstFrom(30), [_at(30)]);
      expect(await firstFrom(31), [_at(40)]);
    });

    test('leave out readings with no heart rate', () async {
      await addReading(_measured(0));
      await addReading(_unavailable(1));
      await addReading(_unavailable(3));
      await addReading(_measured(4));

      expect(await lastBefore(2), [_at(0)]);
      expect(await firstFrom(2), [_at(4)]);
    });

    test('are empty with no readings on that side', () async {
      expect(await lastBefore(0), isEmpty);
      expect(await firstFrom(0), isEmpty);

      await addReading(_measured(0));
      expect(await lastBefore(0), isEmpty);
      expect(await firstFrom(1), isEmpty);
    });
  });

  group('heartRateByMinute', () {
    Future<List<HeartRateSpan>> minutes({int from = 0, int to = 3600}) async =>
        _loaded(await store.heartRateByMinute(from: _at(from), to: _at(to)));

    HeartRateSpan span(
      int first,
      int last, {
      required int lowest,
      required double average,
      required int highest,
    }) => HeartRateSpan(
      firstAt: _at(first),
      lastAt: _at(last),
      lowest: beatsPerMinuteOf(lowest),
      average: averageHeartRateOf(average),
      highest: beatsPerMinuteOf(highest),
    );

    Future<void> addAll(Iterable<StoredReading> readings) async => expect(
      await store.addAll([for (final r in readings) store.pendingReading(r)]),
      ReadingStoreResult.done,
    );

    test('is empty without readings', () async {
      expect(await minutes(), isEmpty);
    });

    test("gives each minute's lowest, average and highest, oldest "
        'first', () async {
      await addAll([
        _measured(60, bpm: 100),
        _measured(50, bpm: 71),
        _measured(55, bpm: 80),
        _measured(45, bpm: 70),
      ]);

      expect(await minutes(), [
        span(45, 55, lowest: 70, average: 221 / 3, highest: 80),
        span(60, 60, lowest: 100, average: 100, highest: 100),
      ]);
    });

    test('splits a minute at a gap of more than 10 seconds', () async {
      await addAll([
        _measured(0, bpm: 60),
        _measured(10, bpm: 62),
        _measured(21, bpm: 90),
        _measured(22, bpm: 92),
      ]);

      expect(await minutes(), [
        span(0, 10, lowest: 60, average: 61, highest: 62),
        span(21, 22, lowest: 90, average: 91, highest: 92),
      ]);
    });

    test('counts time with no heart rate as a gap, even while the strap is '
        'sending', () async {
      await addAll([
        _measured(0),
        for (var second = 1; second < 20; second++) _unavailable(second),
        _measured(20),
      ]);

      expect(await minutes(), [
        span(0, 0, lowest: 72, average: 72, highest: 72),
        span(20, 20, lowest: 72, average: 72, highest: 72),
      ]);
    });

    test('includes the start of the range, but not the end', () async {
      await addAll([_measured(0), _measured(60), _measured(120)]);

      expect(await minutes(from: 60, to: 120), [
        span(60, 60, lowest: 72, average: 72, highest: 72),
      ]);
    });

    test('leaves out and reports stored heart rates that are not '
        'valid', () async {
      await addAll([_measured(0)]);
      for (final bpm in [0, 300]) {
        await database.customStatement(
          'INSERT INTO readings (measured_at, beats_per_minute, skin_contact) '
          'VALUES (?, ?, ?)',
          [_at(1).microsecondsSinceEpoch, bpm, 'detected'],
        );
      }

      expect(await minutes(), [
        span(0, 0, lowest: 72, average: 72, highest: 72),
      ]);
      expect(tracker.errors, hasLength(1));
    });

    test('says so when the database fails', () async {
      await database.customStatement('DROP TABLE readings');

      expect(
        await store.heartRateByMinute(from: _at(0), to: _at(60)),
        const ReadingStoreQuery<HeartRateSpan>.failed(),
      );
      expect(tracker.errors, hasLength(1));
    });
  });

  group('readings', () {
    test(
      'come back as stored, with their RR intervals, oldest first',
      () async {
        final readings = [
          _measured(
            2,
            bpm: 75,
            rrIntervals: const [
              Duration(microseconds: 812500),
              Duration(microseconds: 799000),
            ],
          ),
          _unavailable(1),
          _measured(0, bpm: 64),
        ];
        for (final reading in readings) {
          expect(await store.addReading(reading), ReadingStoreResult.done);
        }

        expect(await allReadings(), readings.reversed);
        expect(tracker.errors, isEmpty);
      },
    );

    test('come back in UTC, at the same moment, to the microsecond', () async {
      final local = DateTime.fromMicrosecondsSinceEpoch(
        _start.microsecondsSinceEpoch + 123,
      );
      await addReading(
        StoredReading(
          sample: HeartRateSample.unavailable(
            timestamp: local,
            reason: HeartRateUnavailableReason.zeroBeatsPerMinute,
          ),
        ),
      );

      final timestamp = (await allReadings()).single.sample.timestamp;
      expect(timestamp.isUtc, isTrue);
      expect(timestamp, local.toUtc());
    });

    test(
      'between two times include the first and leave out the last',
      () async {
        for (final seconds in [0, 1, 2, 3]) {
          await addReading(_measured(seconds));
        }

        final readings = _loaded(
          await store.readingsBetween(from: _at(1), to: _at(3)),
        );
        expect(readings.map((reading) => reading.sample.timestamp), [
          _at(1),
          _at(2),
        ]);
      },
    );

    test("that aren't valid are left out, and reported", () async {
      await addReading(_measured(0));
      // Rows the store never writes: a bpm out of range, and names that
      // aren't values of their enums.
      await database.customStatement(
        'INSERT INTO readings (measured_at, beats_per_minute, '
        "skin_contact) VALUES (?, 300, 'detected'), (?, 70, 'maybe')",
        [_at(1), _at(2)].map((t) => t.microsecondsSinceEpoch).toList(),
      );
      await database.customStatement(
        'INSERT INTO readings (measured_at, unavailable_reason) '
        "VALUES (?, 'asleep')",
        [_at(4).microsecondsSinceEpoch],
      );

      expect(await allReadings(), [_measured(0)]);
      expect(
        tracker.errors.single.message,
        'Left out 3 stored readings that are not valid',
      );
      expect(tracker.errors.single.fatal, isFalse);
    });

    test("can't be stored measured and unavailable at once, or neither", () {
      Future<void> insert(String columns, List<Object> values) =>
          database.customStatement(
            // The test's own column names and placeholders, no outside
            // values: those are bound.
            // ignore: pulselink_lints/avoid_sql_string_building
            'INSERT INTO readings (measured_at, $columns) '
            'VALUES (0, ${List.filled(values.length, '?').join(', ')})',
            values,
          );

      expect(
        insert('beats_per_minute, skin_contact, unavailable_reason', [
          70,
          'detected',
          'noSkinContact',
        ]),
        throwsA(isA<SqliteException>()),
      );
      expect(
        insert('skin_contact', ['detected']),
        throwsA(isA<SqliteException>()),
      );
      return expectLater(
        database.customStatement(
          'INSERT INTO readings (measured_at) VALUES (0)',
        ),
        throwsA(isA<SqliteException>()),
      );
    });
  });

  group('connection events', () {
    test('come back as stored, oldest first', () async {
      final events = [
        _event(5, ConnectionEventKind.lost),
        _event(0, ConnectionEventKind.receiving),
        _event(9, ConnectionEventKind.stopped),
      ];
      for (final event in events) {
        expect(await store.addConnectionEvent(event), ReadingStoreResult.done);
      }

      expect(await allEvents(), [events[1], events[0], events[2]]);
    });

    test("that aren't valid are left out, and reported", () async {
      await addEvent(_event(0, ConnectionEventKind.receiving));
      await database.customStatement(
        'INSERT INTO connection_events (occurred_at, kind) '
        "VALUES (?, 'paused'), (?, 'asleep')",
        [_at(1).microsecondsSinceEpoch, _at(2).microsecondsSinceEpoch],
      );

      expect(await allEvents(), [_event(0, ConnectionEventKind.receiving)]);
      expect(
        tracker.errors.single.message,
        'Left out 2 stored connection events that are not valid',
      );
    });
  });

  test('deleteBefore deletes older readings with their RR intervals, and '
      'older connection events', () async {
    const rr = [Duration(milliseconds: 800)];
    for (final seconds in [0, 1, 2]) {
      await addReading(_measured(seconds, rrIntervals: rr));
      await addEvent(_event(seconds, ConnectionEventKind.receiving));
    }

    expect(await store.deleteBefore(_at(2)), ReadingStoreResult.done);

    expect(await allReadings(), [_measured(2, rrIntervals: rr)]);
    expect(await allEvents(), [_event(2, ConnectionEventKind.receiving)]);
    // The cascade took the deleted readings' RR intervals with them.
    expect(await database.select(database.rrIntervals).get(), hasLength(1));
  });

  group('when the device is out of storage', () {
    setUp(() async {
      store = DriftReadingStore(
        database: database,
        tracker: tracker,
        makeRoomBatch: 50,
      );
      // Opens the database, then lets it grow no further.
      await allReadings();
      final pages = await database
          .customSelect('PRAGMA page_count')
          .getSingle();
      await database.customStatement(
        // A pragma takes no bound variables; the value is an int SQLite
        // returned.
        // ignore: pulselink_lints/avoid_sql_string_building
        'PRAGMA max_page_count = ${pages.read<int>('page_count')}',
      );
    });

    /// A reading too big for the database's free space: its RR intervals
    /// need pages of their own.
    final tooBig = _measured(
      0,
      rrIntervals: List.filled(3000, const Duration(milliseconds: 800)),
    );

    test('deletes the oldest readings to make room, a batch at a time, and '
        'notes it', () async {
      // Far more than the pages the tables already have can hold.
      for (var seconds = 0; seconds < 1000; seconds++) {
        await addReading(_measured(seconds));
      }

      final kept = await allReadings();
      expect(kept.last, _measured(999));
      expect(kept.first.sample.timestamp, isNot(_at(0)));
      expect(kept.length % 50, 1000 % 50);
      expect(tracker.errors, isEmpty);
      expect(
        tracker.infos.map((info) => info.message),
        containsAll([
          "Couldn't store readings: storage is full",
          'Deleted the oldest 50 readings to make room',
        ]),
      );
    });

    test('reports each result on addResults, once making room is '
        'done', () async {
      final results = <ReadingStoreResult>[];
      final subscription = store.addResults.listen(results.add);
      addTearDown(subscription.cancel);

      await addReading(_measured(0));
      expect(await store.addReading(tooBig), ReadingStoreResult.storageFull);
      await pumpEventQueue();

      expect(results, [
        ReadingStoreResult.done,
        ReadingStoreResult.storageFull,
      ]);
    });

    test('says storage is full once there are no readings left to delete, '
        'and notes it rather than reporting an error', () async {
      expect(await store.addReading(tooBig), ReadingStoreResult.storageFull);
      expect(await allReadings(), isEmpty);
      expect(tracker.errors, isEmpty);
      expect(
        tracker.infos.single.message,
        "Couldn't store readings: storage is full",
      );
    });

    test('deletes only one batch for readings that still do not fit, until '
        'one is stored', () async {
      for (var seconds = 0; seconds < 120; seconds++) {
        await addReading(_measured(seconds));
      }
      final before = (await allReadings()).length;

      expect(await store.addReading(tooBig), ReadingStoreResult.storageFull);
      expect(await store.addReading(tooBig), ReadingStoreResult.storageFull);
      expect(await allReadings(), hasLength(before - 50));

      await addReading(_measured(120));
      expect(await store.addReading(tooBig), ReadingStoreResult.storageFull);
      expect(await allReadings(), hasLength(before + 1 - 100));
    });

    test('says the store failed when deleting to make room fails, and '
        'reports it', () async {
      final failing = PulseLinkDatabase(
        NativeDatabase.memory().interceptWith(
          _FailingStatements(
            insertsFull: true,
            failing: 'DELETE FROM readings WHERE id IN',
            error: SqliteException(extendedResultCode: 1, message: 'broken'),
          ),
        ),
      );
      addTearDown(failing.close);
      final failingStore = DriftReadingStore(
        database: failing,
        tracker: tracker,
      );

      expect(
        await failingStore.addReading(_measured(0)),
        ReadingStoreResult.failed,
      );
      expect(
        tracker.errors.single.message,
        "Couldn't delete the oldest readings",
      );
    });

    test('a different failure after it is still reported', () async {
      expect(await store.addReading(tooBig), ReadingStoreResult.storageFull);
      await database.customStatement('PRAGMA max_page_count = 1000000');
      await database.customStatement('DROP TABLE rr_intervals');
      await database.customStatement('DROP TABLE readings');

      expect(await store.addReading(_measured(0)), ReadingStoreResult.failed);
      expect(tracker.infos, hasLength(1));
      expect(tracker.errors.single.error, isA<SqliteException>());
    });
  });

  group('when the database fails', () {
    setUp(() async {
      await allReadings();
      await database.customStatement('DROP TABLE rr_intervals');
      await database.customStatement('DROP TABLE readings');
      await database.customStatement('DROP TABLE connection_events');
    });

    test(
      'changes fail, and the first of a run of failures is reported',
      () async {
        expect(await store.addReading(_measured(0)), ReadingStoreResult.failed);
        expect(
          await store.addConnectionEvent(_event(0, ConnectionEventKind.lost)),
          ReadingStoreResult.failed,
        );
        expect(await store.deleteBefore(_at(0)), ReadingStoreResult.failed);

        final error = tracker.errors.single;
        expect(error.message, "Couldn't store readings");
        expect(error.name, 'readings');
        expect(error.error, isA<SqliteException>());
        expect(error.fatal, isFalse);
      },
    );

    test('queries fail', () async {
      expect(
        await store.readingsBetween(from: _at(0), to: _at(1)),
        const ReadingStoreQuery<StoredReading>.failed(),
      );
      expect(
        await store.connectionEventsBetween(from: _at(0), to: _at(1)),
        const ReadingStoreQuery<ConnectionEvent>.failed(),
      );
      expect(
        await store.lastHeartRateBefore(_at(0)),
        const ReadingStoreQuery<DateTime>.failed(),
      );
      expect(
        await store.firstHeartRateFrom(_at(0)),
        const ReadingStoreQuery<DateTime>.failed(),
      );
      expect(tracker.errors.single.message, "Couldn't read readings");
    });

    test('a failure after a success is reported again', () async {
      expect(await store.addReading(_measured(0)), ReadingStoreResult.failed);
      await database.customStatement(
        'CREATE TABLE connection_events (id INTEGER PRIMARY KEY, '
        'occurred_at INTEGER, kind TEXT)',
      );
      // A success ends the run of failures.
      await addEvent(_event(0, ConnectionEventKind.lost));
      expect(await store.addReading(_measured(1)), ReadingStoreResult.failed);

      expect(tracker.errors, hasLength(2));
    });
  });

  test('a failure on a background isolate is caught too', () async {
    final directory = await Directory.systemTemp.createTemp('pulselink');
    addTearDown(() => directory.delete(recursive: true));
    final background = PulseLinkDatabase(
      NativeDatabase.createInBackground(File('${directory.path}/test.sqlite')),
    );
    addTearDown(background.close);
    final backgroundStore = DriftReadingStore(
      database: background,
      tracker: tracker,
    );
    expect(
      await backgroundStore.addReading(_measured(0)),
      ReadingStoreResult.done,
    );
    await background.customStatement('DROP TABLE rr_intervals');
    await background.customStatement('DROP TABLE readings');

    expect(
      await backgroundStore.addReading(_measured(1)),
      ReadingStoreResult.failed,
    );
    expect(tracker.errors.single.message, "Couldn't store readings");
  });

  test('a full disk on a background isolate is recognized when rolling back '
      'fails too', () async {
    final directory = await Directory.systemTemp.createTemp('pulselink');
    addTearDown(() => directory.delete(recursive: true));
    final background = PulseLinkDatabase(
      NativeDatabase.createInBackground(File('${directory.path}/test.sqlite'))
          .interceptWith(_FailingRollback()),
    );
    addTearDown(background.close);
    final pages = await background
        .customSelect('PRAGMA page_count')
        .getSingle();
    await background.customStatement(
      // A pragma takes no bound variables; the value is an int SQLite
      // returned.
      // ignore: pulselink_lints/avoid_sql_string_building
      'PRAGMA max_page_count = ${pages.read<int>('page_count')}',
    );
    final backgroundStore = DriftReadingStore(
      database: background,
      tracker: tracker,
    );

    expect(
      await backgroundStore.addReading(
        _measured(
          0,
          rrIntervals: List.filled(3000, const Duration(milliseconds: 800)),
        ),
      ),
      ReadingStoreResult.storageFull,
    );
    expect(tracker.errors, isEmpty);
    expect(
      tracker.infos.single.message,
      "Couldn't store readings: storage is full",
    );
  });

  group('the journal space reserved for deleting on a full disk', () {
    late File file;
    late File journal;

    setUp(() async {
      final directory = await Directory.systemTemp.createTemp('pulselink');
      addTearDown(() => directory.delete(recursive: true));
      file = File('${directory.path}/test.sqlite');
      journal = File('${file.path}-journal');
    });

    PulseLinkDatabase open() {
      final opened = PulseLinkDatabase(NativeDatabase(file));
      addTearDown(opened.close);
      return opened;
    }

    test('is there from the first reading, and is enough to delete an hour '
        'of readings at 240 bpm', () async {
      final onDisk = open();
      final onDiskStore = DriftReadingStore(database: onDisk, tracker: tracker);
      expect(
        await onDiskStore.addReading(_measured(0)),
        ReadingStoreResult.done,
      );
      final reserved = journal.lengthSync();
      expect(reserved, greaterThanOrEqualTo(1024 * 1024));

      // Stored one at a time, as the app does, so that only the delete could
      // need more of the journal.
      const rr = Duration(milliseconds: 250);
      for (var seconds = 1; seconds <= 4000; seconds++) {
        expect(
          await onDiskStore.addReading(
            _measured(seconds, rrIntervals: [rr, rr, rr, rr]),
          ),
          ReadingStoreResult.done,
        );
      }
      // The batch the store deletes by default.
      expect(
        await onDiskStore.deleteBefore(_at(3600)),
        ReadingStoreResult.done,
      );

      expect(await onDisk.select(onDisk.readings).get(), hasLength(401));
      expect(journal.lengthSync(), reserved);
    });

    test(
      'is still there after the app is reopened, with every reading',
      () async {
        final first = open();
        final firstStore = DriftReadingStore(database: first, tracker: tracker);
        expect(
          await firstStore.addReading(_measured(0)),
          ReadingStoreResult.done,
        );
        final reserved = journal.lengthSync();
        await first.close();

        final second = open();
        final secondStore = DriftReadingStore(
          database: second,
          tracker: tracker,
        );
        expect(
          await secondStore.addReading(_measured(1)),
          ReadingStoreResult.done,
        );

        expect(await second.select(second.readings).get(), hasLength(2));
        expect(journal.lengthSync(), reserved);
      },
    );

    for (final (description, errorCode, infos, errors) in [
      ('a full disk, which is noted', 28, 1, 0),
      ('any other failure, which is reported', 13, 0, 1),
    ]) {
      test('failing with $description, still leaves the reading '
          'stored', () async {
        final onDisk = _UnreservableDatabase(
          NativeDatabase(file),
          FileSystemException('write failed', '', OSError('', errorCode)),
        );
        addTearDown(onDisk.close);
        final onDiskStore = DriftReadingStore(
          database: onDisk,
          tracker: tracker,
        );

        expect(
          await onDiskStore.addReading(_measured(0)),
          ReadingStoreResult.done,
        );
        expect(
          await onDiskStore.addReading(_measured(1)),
          ReadingStoreResult.done,
        );

        expect(tracker.infos, hasLength(infos));
        expect(tracker.errors, hasLength(errors));
      });
    }
  });

  test('keeps the journal file between transactions, so a full disk need not '
      'create it', () async {
    final directory = await Directory.systemTemp.createTemp('pulselink');
    addTearDown(() => directory.delete(recursive: true));
    final file = File('${directory.path}/test.sqlite');
    final onDisk = PulseLinkDatabase(NativeDatabase(file));
    addTearDown(onDisk.close);
    final onDiskStore = DriftReadingStore(database: onDisk, tracker: tracker);

    expect(await onDiskStore.addReading(_measured(0)), ReadingStoreResult.done);
    expect(File('${file.path}-journal').existsSync(), isTrue);
  });

  for (final (description, open) in [
    ('', NativeDatabase.new),
    (' on a background isolate', NativeDatabase.createInBackground),
  ]) {
    test('a reported failure$description leaves out the values being '
        'stored, which are health data', () async {
      final directory = await Directory.systemTemp.createTemp('pulselink');
      addTearDown(() => directory.delete(recursive: true));
      final broken = PulseLinkDatabase(
        open(File('${directory.path}/test.sqlite')),
      );
      addTearDown(broken.close);
      await broken.customStatement(
        'CREATE TRIGGER broken BEFORE INSERT ON readings '
        "BEGIN SELECT RAISE(ABORT, 'broken'); END",
      );
      final brokenStore = DriftReadingStore(database: broken, tracker: tracker);

      expect(
        await brokenStore.addReading(_measured(0)),
        ReadingStoreResult.failed,
      );

      final error = tracker.errors.single.error;
      expect(error, isA<SqliteException>());
      expect('$error', contains('broken'));
      // SQL with its values left out, as `?`.
      expect('$error', contains('INSERT INTO "readings"'));
      expect('$error', isNot(contains('parameters')));
      expect('$error', isNot(contains(SkinContact.detected.name)));
    });
  }

  group('when the database file fails to open, the first call', () {
    for (final (description, error) in <(String, Exception)>[
      ('with a file system error', const FileSystemException('no access')),
      ('with a platform error', PlatformException(code: 'no-folder')),
      ('with no plugin', MissingPluginException()),
    ]) {
      test(description, () async {
        final unopenable = PulseLinkDatabase(
          LazyDatabase(() => Future.error(error)),
        );
        final failing = DriftReadingStore(
          database: unopenable,
          tracker: tracker,
        );

        expect(
          await failing.addReading(_measured(0)),
          ReadingStoreResult.failed,
        );
        expect(tracker.errors.single.error, same(error));
      });
    }
  });
}

/// Can't reserve journal space.
class _UnreservableDatabase extends PulseLinkDatabase {
  new(super.e, this.error);

  final Exception error;

  @override
  Future<void> reserveJournalSpace() => Future.error(error);
}

/// Rolls back, then fails, as SQLite does when it has already ended the
/// transaction itself.
class _FailingRollback extends QueryInterceptor {
  @override
  Future<void> rollbackTransaction(TransactionExecutor inner) async {
    await super.rollbackTransaction(inner);
    throw SqliteException(
      extendedResultCode: 1,
      message: 'cannot rollback - no transaction is active',
    );
  }
}

/// Fails each statement that contains [failing] with [error], and, if
/// [insertsFull], says the disk is full for every reading inserted.
class _FailingStatements extends QueryInterceptor {
  new({required this.failing, required this.error, this.insertsFull = false});

  final String failing;
  final Object error;
  final bool insertsFull;

  Future<T> _run<T>(String statement, Future<T> Function() body) {
    if (statement.contains(failing)) {
      return Future.error(error);
    }
    return body();
  }

  @override
  Future<int> runInsert(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    if (insertsFull && statement.contains('INSERT INTO "readings"')) {
      // SQLITE_FULL.
      return Future.error(
        SqliteException(extendedResultCode: 13, message: 'disk is full'),
      );
    }
    return _run(statement, () => executor.runInsert(statement, args));
  }

  @override
  Future<int> runUpdate(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) => _run(statement, () => executor.runUpdate(statement, args));

  @override
  Future<int> runDelete(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) => _run(statement, () => executor.runDelete(statement, args));

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) => _run(statement, () => executor.runSelect(statement, args));
}
