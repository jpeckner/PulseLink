// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'dart:io';
import 'dart:math';

import 'package:meta/meta.dart';
import 'package:pulselink/data/secret_store.dart';
import 'package:pulselink/data/tracker_service.dart';

/// A 256-bit key for the database, as 64 lowercase hex digits. Only hex
/// digits, so it can go into the `PRAGMA hexkey` statement, which takes no
/// bound variables, without changing it.
@immutable
final class DatabaseKey {
  const new _(this.hex);

  /// A new random key, from a cryptographically secure generator.
  factory generate(Random random) => DatabaseKey._(
    [
      for (var i = 0; i < _bytes; i++)
        random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ].join(),
  );

  /// Returns null unless [text] is exactly 64 lowercase hex digits.
  static DatabaseKey? tryParse(String text) =>
      _format.hasMatch(text) ? DatabaseKey._(text) : null;

  static const _bytes = 32;
  static final _format = RegExp('^[0-9a-f]{${_bytes * 2}}\$');

  final String hex;

  @override
  bool operator ==(Object other) => other is DatabaseKey && other.hex == hex;

  @override
  int get hashCode => hex.hashCode;

  // Never the key itself, so it can't reach a log.
  @override
  String toString() => 'DatabaseKey(redacted)';
}

/// The database can't be opened now: its key couldn't be read or stored.
/// The secret store has already reported why. Opening tries again on the
/// next query.
final class DatabaseKeyUnavailable implements Exception {
  const new();

  @override
  String toString() =>
      "DatabaseKeyUnavailable: the database key couldn't be "
      'read or stored';
}

/// Finds the database's key in the secret store, or makes one.
class DatabaseKeys {
  /// `databasePath` gives where the database file is. `random` stands in
  /// for the secure generator in tests.
  new({
    required this._secrets,
    required this._databasePath,
    required this._tracker,
    Random? random,
  }) : _random = random ?? Random.secure();

  final SecretStore _secrets;
  final Future<String> Function() _databasePath;
  final TrackerService _tracker;
  final Random _random;

  /// The stored key or, if there's none, a new one, stored. Throws
  /// [DatabaseKeyUnavailable] if the store can't be read or written, and
  /// lets a file system or platform error deleting an old database through;
  /// the reading store turns both into a failed result.
  ///
  /// Without a key, any database file there can never be read, so it's
  /// deleted first: a phone restored from a backup has the file but not
  /// the key, which never leaves the device. Deleted before the new key is
  /// stored, so a failure in between can't leave a key that doesn't fit
  /// the file. A store that can't be read now never deletes anything.
  Future<DatabaseKey> obtain() async {
    switch (await _secrets.read(SecretName.databaseKey)) {
      case SecretFound(:final value):
        if (DatabaseKey.tryParse(value) case final key?) {
          return key;
        }
        // Only this app writes it, so this shouldn't happen. The message
        // never includes the value.
        _tracker.logError(
          'The stored database key is malformed; starting a new database',
          name: 'readings',
          error: const FormatException('Malformed database key'),
        );
      case SecretMissing():
        break;
      case SecretUnreadable():
        throw const DatabaseKeyUnavailable();
    }

    if (await _deleteDatabase()) {
      _tracker.logInfo(
        'Deleted a database with no key, which could never be read',
        name: 'readings',
      );
    }
    final key = DatabaseKey.generate(_random);
    switch (await _secrets.write(SecretName.databaseKey, key.hex)) {
      case SecretWrite.done:
        return key;
      case SecretWrite.failed:
        throw const DatabaseKeyUnavailable();
    }
  }

  /// Deletes the database file and SQLite's files beside it, returning
  /// whether there were any.
  Future<bool> _deleteDatabase() async {
    final path = await _databasePath();
    var deleted = false;
    for (final suffix in const ['', '-wal', '-shm', '-journal']) {
      final file = File('$path$suffix');
      if (file.existsSync()) {
        await file.delete();
        deleted = true;
      }
    }
    return deleted;
  }
}
