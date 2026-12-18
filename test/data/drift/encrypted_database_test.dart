// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pulselink/data/drift/database_key.dart';
import 'package:pulselink/data/drift/drift_reading_store.dart';
import 'package:pulselink/data/drift/encrypted_database.dart';
import 'package:pulselink/data/drift/pulselink_database.dart';
import 'package:pulselink/data/reading_store.dart';
import 'package:pulselink/data/secret_store.dart';
import 'package:pulselink/domain/heart_rate_sample.dart';
import 'package:pulselink/domain/stored_reading.dart';
import 'package:sqlite3/sqlite3.dart';

import '../../helpers/beats_per_minute.dart';
import '../../helpers/fake_secret_store.dart';
import '../../helpers/recording_reading_store.dart';
import '../../helpers/recording_tracker_service.dart';

final _reading = StoredReading(
  sample: HeartRateSample.measured(
    beatsPerMinute: beatsPerMinuteOf(72),
    timestamp: DateTime.utc(2026, 12, 16, 9),
    skinContact: SkinContact.detected,
  ),
);

void main() {
  late Directory folder;
  late String path;
  late FakeSecretStore secrets;
  late RecordingTrackerService tracker;

  setUp(() {
    folder = Directory.systemTemp.createTempSync('encrypted_database_test');
    path = '${folder.path}/pulselink.sqlite';
    secrets = FakeSecretStore();
    tracker = RecordingTrackerService();
  });

  tearDown(() => folder.deleteSync(recursive: true));

  QueryExecutor connect(DatabaseUnlock unlock) =>
      NativeDatabase(File(path), setup: unlock);

  EncryptedDatabase encrypted() => EncryptedDatabase(
    keys: DatabaseKeys(
      secrets: secrets,
      databasePath: () async => path,
      tracker: tracker,
    ),
    connect: connect,
  );

  Future<ReadingStoreResult> storeOne(PulseLinkDatabase database) =>
      DriftReadingStore(
        database: database,
        tracker: tracker,
      ).addReading(_reading);

  test('stores readings encrypted: the file is unreadable without the '
      'key', () async {
    final database = PulseLinkDatabase(encrypted());
    expect(await storeOne(database), ReadingStoreResult.done);
    await database.close();

    final bytes = File(path).readAsBytesSync();
    expect(String.fromCharCodes(bytes.take(15)), isNot('SQLite format 3'));
    final plain = sqlite3.open(path);
    addTearDown(plain.close);
    expect(
      () => plain.select('SELECT count(*) FROM sqlite_schema'),
      throwsA(isA<SqliteException>()),
    );
  });

  test('reopens with the stored key', () async {
    final first = PulseLinkDatabase(encrypted());
    expect(await storeOne(first), ReadingStoreResult.done);
    await first.close();

    final second = PulseLinkDatabase(encrypted());
    addTearDown(second.close);
    expect(await second.select(second.readings).get(), hasLength(1));
  });

  test('fails to open with the wrong key', () async {
    final database = PulseLinkDatabase(encrypted());
    expect(await storeOne(database), ReadingStoreResult.done);
    await database.close();

    // Another key in the store, as if it had been replaced.
    secrets.secrets[SecretName.databaseKey] = DatabaseKey.generate(
      Random.secure(),
    ).hex;
    final wrong = PulseLinkDatabase(encrypted());
    addTearDown(wrong.close);
    expect(await storeOne(wrong), ReadingStoreResult.failed);
  });

  test('fails while the key is unreadable, then opens once it can be '
      'read', () async {
    secrets.unreadable = true;
    final database = PulseLinkDatabase(encrypted());
    addTearDown(database.close);
    final store = DriftReadingStore(database: database, tracker: tracker);

    expect(await store.addReading(_reading), ReadingStoreResult.failed);
    expect(tracker.errors.single.error, isA<DatabaseKeyUnavailable>());

    secrets.unreadable = false;
    expect(await store.addReading(_reading), ReadingStoreResult.done);
  });

  test('closes when it never opened', () async {
    final database = encrypted();

    await database.close();
  });

  test('closes while an open is in progress, and the store finishes '
      'rather than hanging', () async {
    final database = PulseLinkDatabase(encrypted());
    final store = DriftReadingStore(database: database, tracker: tracker);
    final adding = store.addReading(_reading);

    await database.close();

    await expectLater(adding, completes);
  });

  test('closes after the database file got in the way of opening', () async {
    final database = PulseLinkDatabase(
      EncryptedDatabase(
        keys: DatabaseKeys(
          secrets: secrets,
          databasePath: () async => throw const FileSystemException('denied'),
          tracker: tracker,
        ),
        connect: connect,
      ),
    );
    expect(await storeOne(database), ReadingStoreResult.failed);

    await database.close();
  });

  test('closes after failing to open', () async {
    secrets.unreadable = true;
    final database = PulseLinkDatabase(encrypted());
    expect(await storeOne(database), ReadingStoreResult.failed);

    await database.close();
  });
}
