// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:pulselink/data/reading_store.dart';
import 'package:pulselink/data/tracker_service.dart';

/// Deletes stored readings once they're older than [keepFor], so the
/// database can't grow without bound: when started, then at the first
/// reading stored at least [checkEvery] after the last deletion.
///
/// Driven by the store's own results rather than a timer, or what the app
/// shows: the store only grows as readings are stored, and nothing needs
/// deleting while none are.
class ReadingRetention {
  /// Each deletion, and why one didn't happen, is noted to `tracker`.
  new({
    required this._store,
    required this._tracker,
    this.keepFor = const Duration(days: 30),
    this.checkEvery = const Duration(days: 1),
  });

  /// How long readings are kept.
  final Duration keepFor;

  /// How often old readings are deleted, after the first time.
  final Duration checkEvery;

  final ReadingStore _store;
  final TrackerService _tracker;

  StreamSubscription<ReadingStoreResult>? _subscription;
  bool _isClosed = false;

  /// When old readings were last deleted, by the clock.
  DateTime? _lastDeleted;

  /// Deletes old readings now, then as readings are stored. Safe to call
  /// more than once; does nothing after [close].
  void start() {
    if (_isClosed || _subscription != null) {
      return;
    }
    _deleteOld();
    // No onError: the store's results never carry errors.
    _subscription = _store.addReadingResults.listen(_onStored);
  }

  /// Stops deleting. A deletion already sent still finishes.
  Future<void> close() async {
    _isClosed = true;
    try {
      await _subscription?.cancel();
    } finally {
      // Cleared even if cancelling failed, so start() after close can't
      // subscribe again.
      _subscription = null;
    }
  }

  void _onStored(ReadingStoreResult result) {
    // Guards against a stream that still delivers after a failed cancel.
    if (_isClosed) {
      return;
    }
    switch (result) {
      case ReadingStoreResult.done:
        final lastDeleted = _lastDeleted;
        // A clock set back counts as due, so deleting can't stall until it
        // catches up.
        final now = clock.now();
        if (lastDeleted == null ||
            now.isBefore(lastDeleted) ||
            now.difference(lastDeleted) >= checkEvery) {
          _deleteOld();
        }
      case ReadingStoreResult.storageFull || ReadingStoreResult.failed:
        // Nothing was stored, so the store didn't grow. A full store has
        // already deleted its oldest readings to make room.
        break;
    }
  }

  void _deleteOld() {
    final now = clock.now();
    _lastDeleted = now;
    final cutoff = now.subtract(keepFor);
    // Not awaited: nothing waits for it. Expected failures come back as
    // results, which are noted; the next check tries again. A store only
    // throws on a bug; that's left uncaught for the zone's error handler to
    // report.
    unawaited(
      Future.sync(() => _store.deleteBefore(cutoff)).then((result) {
        final description = switch (result) {
          ReadingStoreResult.done => 'deleted',
          ReadingStoreResult.storageFull => 'not deleted, storage is full',
          ReadingStoreResult.failed => 'not deleted, the store failed',
        };
        _tracker.logInfo(
          'Readings before ${cutoff.toUtc().toIso8601String()}: $description',
          name: 'readings',
        );
      }),
    );
  }
}
