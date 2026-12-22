// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'dart:math';

import 'package:clock/clock.dart';
import 'package:pulselink/data/reading_store.dart';

/// How close what's waiting to be stored is to the most [UnsavedQueue]
/// keeps.
enum UnsavedLimit {
  /// Well under it.
  farOff,

  /// Seven eighths of the way there, about half an hour from it at one
  /// reading a second: soon the oldest will be dropped.
  near,

  /// At it: the oldest are being dropped, to keep memory in bounds.
  reached,
}

/// What `ReadingRecorder` has yet to store, oldest first, in memory.
///
/// Only one batch is stored at a time: [startBatch] gives it, then
/// [batchStored] or [batchFailed] says how that went. Its writes stay at the
/// front until they're stored, so a failure loses nothing and keeps the
/// order.
class UnsavedQueue {
  /// A batch has at most `batchSize` writes. At most `maxUnsaved` wait,
  /// counting those in a batch being stored: past that, the oldest not in
  /// one is dropped for each that's added.
  new({required this._batchSize, required this._maxUnsaved});

  final int _batchSize;
  final int _maxUnsaved;

  /// Oldest first. The first [_inBatch] are being stored now.
  final _unsaved = <({PendingWrite write, DateTime arrivedAt})>[];

  /// How many of [_unsaved] are in the batch being stored now.
  int _inBatch = 0;

  bool _droppedSome = false;

  /// Whether any were dropped since a batch was last stored.
  bool get droppedSome => _droppedSome;

  /// How close what's waiting is to the most kept. Once reached, it stays
  /// reached until a batch is stored, since what was dropped is gone.
  UnsavedLimit get limit {
    if (_droppedSome) {
      return UnsavedLimit.reached;
    }
    return _unsaved.length >= _maxUnsaved * 7 ~/ 8
        ? UnsavedLimit.near
        : UnsavedLimit.farOff;
  }

  /// Adds [write], which arrived now.
  void add(PendingWrite write) {
    _unsaved.add((write: write, arrivedAt: clock.now()));
    if (_unsaved.length > _maxUnsaved) {
      // Never past the end: the one just added isn't in the batch.
      _unsaved.removeAt(_inBatch);
      _droppedSome = true;
    }
  }

  /// The oldest writes, to store now, or null if none are waiting.
  UnsavedBatch? startBatch() {
    final oldest = _unsaved.firstOrNull;
    if (oldest == null) {
      return null;
    }
    _inBatch = min(_batchSize, _unsaved.length);
    return (
      writes: [for (final unsaved in _unsaved.take(_inBatch)) unsaved.write],
      oldestArrivedAt: oldest.arrivedAt,
    );
  }

  /// The batch was stored: takes it off the queue.
  void batchStored() {
    // Still at the front: only what's not in the batch is ever dropped.
    _unsaved.removeRange(0, _inBatch);
    _inBatch = 0;
    _droppedSome = false;
  }

  /// The batch wasn't stored: its writes wait with the rest.
  void batchFailed() => _inBatch = 0;
}

/// Writes to store together, oldest first, and when the oldest arrived, by
/// the clock.
typedef UnsavedBatch = ({List<PendingWrite> writes, DateTime oldestArrivedAt});
