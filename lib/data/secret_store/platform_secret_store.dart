// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:pulselink/data/secret_store.dart';
import 'package:pulselink/data/tracker_service.dart';

/// The platform's secure storage, through flutter_secure_storage: the iOS
/// Keychain, and on Android, values encrypted with AES-GCM under a key
/// held in the Android Keystore.
class PlatformSecretStore implements SecretStore {
  /// [storage] stands in for the platform's in tests. A failure is reported
  /// to `tracker`.
  new({required this._tracker, FlutterSecureStorage? storage})
    : _storage =
          storage ??
          const FlutterSecureStorage(iOptions: iOS, aOptions: android);

  /// After the iPhone is first unlocked since it started, so recording can
  /// carry on in the background while it's locked, and on this device only:
  /// never synced to iCloud Keychain, and never restored onto another
  /// phone.
  static const iOS = IOSOptions(
    accessibility: KeychainAccessibility.first_unlock_this_device,
  );

  /// Never wiped on an error: a secret that can't be read right now is
  /// reported and tried again later, rather than deleted, which would lose
  /// what it protects.
  static const android = AndroidOptions(resetOnError: false);

  final FlutterSecureStorage _storage;
  final TrackerService _tracker;

  @override
  Future<SecretRead> read(SecretName name) async {
    try {
      return switch (await _storage.read(key: name.storageKey)) {
        final value? => SecretFound(value),
        null => const SecretMissing(),
      };
    } on PlatformException catch (error, stackTrace) {
      _report('read', error, stackTrace);
      return const SecretUnreadable();
    }
  }

  @override
  Future<SecretWrite> write(SecretName name, String value) async {
    try {
      await _storage.write(key: name.storageKey, value: value);
      return SecretWrite.done;
    } on PlatformException catch (error, stackTrace) {
      _report('write', error, stackTrace);
      return SecretWrite.failed;
    }
  }

  // Names the action, never the value.
  void _report(String action, PlatformException error, StackTrace stackTrace) =>
      _tracker.logError(
        "Couldn't $action a secret",
        name: 'secrets',
        error: error,
        stackTrace: stackTrace,
      );
}
