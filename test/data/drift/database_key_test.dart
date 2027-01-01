// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:pulselink/data/drift/database_key.dart';
import 'package:pulselink/data/secret_store.dart';

import '../../helpers/fake_secret_store.dart';
import '../../helpers/recording_tracker_service.dart';

void main() {
  group('DatabaseKey', () {
    test('generates 64 lowercase hex digits, different each time', () {
      final random = Random.secure();
      final first = DatabaseKey.generate(random);
      final second = DatabaseKey.generate(random);

      expect(first.hex, matches(RegExp(r'^[0-9a-f]{64}$')));
      expect(first, isNot(second));
      expect(DatabaseKey.tryParse(first.hex), first);
    });

    test('parses only 64 lowercase hex digits', () {
      expect(DatabaseKey.tryParse('a' * 64), isNotNull);
      for (final text in [
        '',
        'a' * 63,
        'a' * 65,
        'A' * 64,
        "${'a' * 62}' ",
        "${'a' * 60}'; --",
      ]) {
        expect(DatabaseKey.tryParse(text), isNull, reason: text);
      }
    });

    test('never shows the key in its description', () {
      final key = DatabaseKey.generate(Random(1));

      expect(key.toString(), isNot(contains(key.hex)));
    });
  });

  group('DatabaseKeys', () {
    late Directory folder;
    late String path;
    late FakeSecretStore secrets;
    late RecordingTrackerService tracker;
    late DatabaseKeys keys;

    setUp(() {
      folder = Directory.systemTemp.createTempSync('database_key_test');
      path = '${folder.path}/pulselink.sqlite';
      secrets = FakeSecretStore();
      tracker = RecordingTrackerService();
      keys = DatabaseKeys(
        secrets: secrets,
        databasePath: () async => path,
        tracker: tracker,
      );
    });

    tearDown(() => folder.deleteSync(recursive: true));

    void writeDatabaseFiles() {
      for (final suffix in ['', '-wal', '-shm', '-journal']) {
        File('$path$suffix').writeAsStringSync('old');
      }
    }

    bool anyDatabaseFiles() => folder.listSync().isNotEmpty;

    test('returns the stored key, leaving the database alone', () async {
      final stored = DatabaseKey.generate(Random.secure());
      secrets.secrets[SecretName.databaseKey] = stored.hex;
      writeDatabaseFiles();

      expect(await keys.obtain(), stored);
      expect(anyDatabaseFiles(), isTrue);
      expect(secrets.writes, 0);
    });

    test('makes and stores a key when there is none', () async {
      final key = await keys.obtain();

      expect(secrets.secrets[SecretName.databaseKey], key.hex);
      expect(await keys.obtain(), key);
      expect(tracker.infos, isEmpty);
    });

    test('deletes a database left without a key before storing a new one, '
        'since it could never be read', () async {
      writeDatabaseFiles();

      final key = await keys.obtain();

      expect(anyDatabaseFiles(), isFalse);
      expect(secrets.secrets[SecretName.databaseKey], key.hex);
      expect(tracker.infos.single.name, 'readings');
      expect(tracker.errors, isEmpty);
    });

    test('replaces a malformed key, reporting it without the value', () async {
      secrets.secrets[SecretName.databaseKey] = 'not a key';
      writeDatabaseFiles();

      final key = await keys.obtain();

      expect(secrets.secrets[SecretName.databaseKey], key.hex);
      expect(anyDatabaseFiles(), isFalse);
      expect(tracker.errors.single.fatal, isFalse);
      expect(tracker.errors.single.message, isNot(contains('not a key')));
      expect('${tracker.errors.single.error}', isNot(contains('not a key')));
    });

    test('leaves the database alone when the store is unreadable, which '
        "doesn't mean the key is gone", () async {
      secrets.unreadable = true;
      writeDatabaseFiles();

      await expectLater(keys.obtain(), throwsA(isA<DatabaseKeyUnavailable>()));
      expect(anyDatabaseFiles(), isTrue);
      expect(secrets.writes, 0);
    });

    test('fails when the new key cannot be stored, with the old database '
        'already gone, so no key is left that does not fit it', () async {
      secrets.failWrites = true;
      writeDatabaseFiles();

      await expectLater(keys.obtain(), throwsA(isA<DatabaseKeyUnavailable>()));
      expect(anyDatabaseFiles(), isFalse);
      expect(secrets.secrets, isEmpty);
    });

    test('lets a failure deleting the old database through, storing no '
        'key', () async {
      writeDatabaseFiles();
      final failing = DatabaseKeys(
        secrets: secrets,
        databasePath: () async => throw const FileSystemException('denied'),
        tracker: tracker,
      );

      await expectLater(failing.obtain(), throwsA(isA<FileSystemException>()));
      expect(secrets.secrets, isEmpty);
    });
  });
}
