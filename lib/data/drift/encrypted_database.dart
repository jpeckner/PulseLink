// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pulselink/data/drift/database_key.dart';
import 'package:sqlite3/common.dart';

/// Where PulseLink's database lives: `database/pulselink.sqlite` in the
/// app's private Application Support folder, which other apps can't read,
/// the Files app doesn't show, and, on iOS, AppDelegate keeps out of
/// backups. Creates the folder if it's missing.
Future<String> pulseLinkDatabasePath() async {
  final support = await getApplicationSupportDirectory();
  final folder = await Directory('${support.path}/database')
      .create(recursive: true);
  return '${folder.path}/pulselink.sqlite';
}

/// Applies the key to a database just opened, and checks it took: what
/// [EncryptedDatabase] runs first on every connection.
typedef DatabaseUnlock = void Function(CommonDatabase database);

/// PulseLink's database, encrypted with the key [DatabaseKeys] finds or
/// makes, at [pulseLinkDatabasePath], on drift's background isolate.
///
/// Like drift's LazyDatabase it opens on first use, so the app starts
/// without waiting for it. Unlike LazyDatabase, a failure to get the key
/// isn't kept: the next query tries again. An iPhone not yet unlocked
/// since it started can't read the key, and once it's unlocked the app
/// should carry on.
class EncryptedDatabase extends QueryExecutor {
  /// [connect] opens the database, running `unlock` first on every
  /// connection; tests pass one that opens a file of their own. It gets the
  /// unlock step rather than the key, so the key never leaves this class.
  new({
    required this._keys,
    QueryExecutor Function(DatabaseUnlock unlock)? connect,
  }) : _connect = connect ?? _driftDatabase;

  final DatabaseKeys _keys;
  final QueryExecutor Function(DatabaseUnlock unlock) _connect;

  QueryExecutor? _opened;
  Future<QueryExecutor>? _opening;

  static QueryExecutor _driftDatabase(DatabaseUnlock unlock) => driftDatabase(
    name: 'pulselink',
    native: DriftNativeOptions(
      databasePath: pulseLinkDatabasePath,
      setup: unlock,
    ),
  );

  // A function of its own, so the closure sent to drift's isolate holds
  // only the key.
  static DatabaseUnlock _unlockWith(DatabaseKey key) =>
      (database) => _unlock(database, key);

  /// Applies [key] to a database just opened, before anything reads it, and
  /// checks it took. Runs on drift's background isolate.
  ///
  /// Throws a SqliteException, which the reading store turns into a failed
  /// result, if the encrypting SQLite3MultipleCiphers isn't the SQLite
  /// loaded (so nothing is ever written unencrypted), or if the key doesn't
  /// fit the file.
  static void _unlock(CommonDatabase database, DatabaseKey key) {
    // A pragma takes no bound variables. The key is 64 hex digits, which
    // DatabaseKey checks, so it can't change the statement.
    // ignore: pulselink_lints/avoid_sql_string_building
    database.execute("PRAGMA hexkey = '${key.hex}'");
    // Plain SQLite has no such function.
    final _ = database.select('SELECT sqlite3mc_version()');
    // Reads the file, so a wrong key fails here, as "file is not a
    // database", rather than in the middle of a query.
    final _ = database.select('SELECT count(*) FROM sqlite_schema');
  }

  @override
  SqlDialect get dialect => SqlDialect.sqlite;

  @override
  Future<bool> ensureOpen(QueryExecutorUser user) async {
    final opened = _opened ?? await (_opening ??= _open());
    return await opened.ensureOpen(user);
  }

  Future<QueryExecutor> _open() async {
    try {
      return _opened = _connect(_unlockWith(await _keys.obtain()));
    } finally {
      // Cleared either way: once opened, _opened is used; after a failure,
      // the next query tries again.
      _opening = null;
    }
  }

  /// The open database. drift always calls ensureOpen before running
  /// anything, so this only fails if the key couldn't be had: as
  /// [DatabaseKeyUnavailable], which the reading store handles.
  QueryExecutor _database() => switch (_opened) {
    final opened? => opened,
    null => throw const DatabaseKeyUnavailable(),
  };

  @override
  QueryExecutor beginExclusive() => _database().beginExclusive();

  @override
  TransactionExecutor beginTransaction() => _database().beginTransaction();

  @override
  Future<void> runBatched(BatchedStatements statements) =>
      Future.sync(() => _database().runBatched(statements));

  @override
  Future<void> runCustom(String statement, [List<Object?>? args]) =>
      Future.sync(() => _database().runCustom(statement, args));

  @override
  Future<int> runDelete(String statement, List<Object?> args) =>
      Future.sync(() => _database().runDelete(statement, args));

  @override
  Future<int> runInsert(String statement, List<Object?> args) =>
      Future.sync(() => _database().runInsert(statement, args));

  @override
  Future<List<Map<String, Object?>>> runSelect(
    String statement,
    List<Object?> args,
  ) => Future.sync(() => _database().runSelect(statement, args));

  @override
  Future<int> runUpdate(String statement, List<Object?> args) =>
      Future.sync(() => _database().runUpdate(statement, args));

  /// Closes the database, waiting first for an open in progress so what it
  /// opens is closed too. An open that failed opened nothing, so there's
  /// nothing to close: its failure already reached the query that started
  /// it, and the reading store reported it.
  @override
  Future<void> close() async {
    if (_opening case final opening?) {
      try {
        // Only waited for: _open keeps what it opens in _opened.
        final _ = await opening;
      } on DatabaseKeyUnavailable {
        return;
      } on FileSystemException {
        return;
      } on PlatformException {
        return;
      } on MissingPluginException {
        return;
      }
    }
    await _opened?.close();
  }
}
