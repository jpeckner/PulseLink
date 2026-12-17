// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:pulselink/data/reading_store.dart';
import 'package:pulselink/data/tracker_service.dart';
import 'package:pulselink/domain/heart_rate_sample.dart';
import 'package:pulselink/domain/stored_reading.dart';

/// Stores each sample, and when samples start and stop arriving.
/// `SwitchableStrapDataSource` hands it every sample from the current
/// source. Nothing waits for it: what's stored, and when storing fails,
/// reach the app through [ReadingStore]'s streams.
///
/// It never says where a sample came from: in debug and profile builds, the
/// store's `RowMarker` marks demo data, as each sample is handed over.
class ReadingRecorder {
  /// Each change in how storing goes is noted to `tracker`.
  new({required this._store, required this._tracker});

  final ReadingStore _store;
  final TrackerService _tracker;

  /// Whether samples are arriving now.
  bool _isReceiving = false;

  /// The last result noted, so a result is noted only when it changes
  /// rather than once a second.
  ReadingStoreResult? _lastResult;

  /// Stores [sample], and, if it's the first since none arrived, that
  /// samples started arriving.
  void record(HeartRateSample sample) {
    // Switching from one source to another goes through stopReceiving, so
    // the next sample counts as the first.
    if (!_isReceiving) {
      _isReceiving = true;
      _addEvent(ConnectionEventKind.receiving);
    }
    // Not awaited: samples keep arriving while it's stored, and the store
    // keeps them in order. Expected failures come back as results, which
    // are noted here and reach the app through the store. A store only
    // throws on a bug; that's left uncaught for the zone's error handler to
    // report. Future.sync makes a store that throws before returning a
    // future fail the same way.
    unawaited(
      Future.sync(() => _store.addReading(StoredReading(sample: sample)))
          .then(_note),
    );
  }

  /// Stores that samples stopped arriving, for the reason in [kind]
  /// (`lost` or `stopped`), if they were arriving.
  void stopReceiving(ConnectionEventKind kind) {
    if (_isReceiving) {
      _isReceiving = false;
      _addEvent(kind);
    }
  }

  void _addEvent(ConnectionEventKind kind) {
    final event = ConnectionEvent(occurredAt: clock.now(), kind: kind);
    // Not awaited: nothing shows connection events yet, so nothing waits
    // for them. Expected failures come back as results, which are noted. A
    // store only throws on a bug; that's left uncaught for the zone's error
    // handler to report. Future.sync makes a store that throws before
    // returning a future fail the same way.
    unawaited(Future.sync(() => _store.addConnectionEvent(event)).then(_note));
  }

  void _note(ReadingStoreResult result) {
    if (result == _lastResult) {
      return;
    }
    _lastResult = result;
    final description = switch (result) {
      ReadingStoreResult.done => 'stored',
      ReadingStoreResult.storageFull => 'not stored, storage is full',
      ReadingStoreResult.failed => 'not stored, the store failed',
    };
    _tracker.logInfo('Readings: $description', name: 'readings');
  }
}
