// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:pulselink/data/secret_store.dart';
import 'package:pulselink/data/secret_store/platform_secret_store.dart';

import '../../helpers/recording_tracker_service.dart';

class _MockStorage extends Mock implements FlutterSecureStorage;

void main() {
  late _MockStorage storage;
  late RecordingTrackerService tracker;
  late PlatformSecretStore store;

  final failure = PlatformException(code: 'locked');
  const name = SecretName.databaseKey;
  final key = name.storageKey;

  setUp(() {
    storage = _MockStorage();
    tracker = RecordingTrackerService();
    store = PlatformSecretStore(tracker: tracker, storage: storage);
  });

  test('keeps secrets on this device only, readable after first unlock, '
      'and never wipes them on an error', () {
    expect(
      PlatformSecretStore.iOS.accessibility,
      KeychainAccessibility.first_unlock_this_device,
    );
    expect(PlatformSecretStore.iOS.synchronizable, isFalse);
    expect(PlatformSecretStore.android.toMap()['resetOnError'], 'false');
  });

  test('stores each secret under a fixed name of its own, so renaming '
      "a case can't lose a stored secret", () {
    expect(SecretName.databaseKey.storageKey, 'pulselink.database_key');
    final keys = SecretName.values.map((name) => name.storageKey);
    expect(keys.toSet(), hasLength(SecretName.values.length));
  });

  group('read', () {
    test('finds a stored secret', () async {
      when(() => storage.read(key: key)).thenAnswer((_) async => 'v');

      final read = await store.read(name);

      expect(read, isA<SecretFound>().having((f) => f.value, 'value', 'v'));
      expect(tracker.errors, isEmpty);
    });

    test('reports none as missing', () async {
      when(() => storage.read(key: key)).thenAnswer((_) async => null);

      expect(await store.read(name), isA<SecretMissing>());
      expect(tracker.errors, isEmpty);
    });

    test('reports a platform failure as unreadable, and the error', () async {
      when(() => storage.read(key: key)).thenThrow(failure);

      expect(await store.read(name), isA<SecretUnreadable>());
      expect(tracker.errors.single.error, failure);
      expect(tracker.errors.single.fatal, isFalse);
    });

    test('never shows a found value in its description', () {
      expect(
        const SecretFound('hunter2').toString(),
        isNot(contains('hunter2')),
      );
    });
  });

  group('write', () {
    test('stores the value', () async {
      when(() => storage.write(key: key, value: 'v')).thenAnswer((_) async {});

      expect(await store.write(name, 'v'), SecretWrite.done);
      verify(() => storage.write(key: key, value: 'v')).called(1);
    });

    test('reports a platform failure as failed, without the value', () async {
      when(() => storage.write(key: key, value: 'v')).thenThrow(failure);

      expect(await store.write(name, 'v'), SecretWrite.failed);
      expect(tracker.errors.single.error, failure);
      expect(tracker.errors.single.message, isNot(contains('v')));
    });
  });
}
