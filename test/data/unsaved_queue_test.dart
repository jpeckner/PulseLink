// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pulselink/data/reading_store.dart';
import 'package:pulselink/data/unsaved_queue.dart';
import 'package:pulselink/domain/stored_reading.dart';

final _start = DateTime.utc(2026, 12, 21, 9);

/// Writes told apart by identity: the queue never looks inside them.
List<PendingWrite> _writes(int count) => [
  for (var i = 0; i < count; i++)
    PendingConnectionEvent(
      ConnectionEvent(occurredAt: _start, kind: ConnectionEventKind.receiving),
    ),
];

void main() {
  UnsavedQueue queueWith({int batchSize = 100, int maxUnsaved = 100}) =>
      UnsavedQueue(batchSize: batchSize, maxUnsaved: maxUnsaved);

  test('has no batch while nothing is waiting', () {
    expect(queueWith().startBatch(), isNull);
  });

  test('gives batches in order, and when the oldest in each arrived', () {
    final writes = _writes(3);
    final queue = queueWith(batchSize: 2);
    for (final (second, write) in writes.indexed) {
      withClock(
        Clock.fixed(_start.add(Duration(seconds: second))),
        () => queue.add(write),
      );
    }

    final first = queue.startBatch();
    expect(first?.writes, writes.sublist(0, 2));
    expect(first?.oldestArrivedAt, _start);
    queue.batchStored();

    final second = queue.startBatch();
    expect(second?.writes, writes.sublist(2));
    expect(second?.oldestArrivedAt, _start.add(const Duration(seconds: 2)));
    queue.batchStored();

    expect(queue.startBatch(), isNull);
  });

  test("a batch keeps only what was waiting when it started, and what's "
      'added since comes next', () {
    final writes = _writes(2);
    final queue = queueWith()..add(writes[0]);
    final first = queue.startBatch();
    queue.add(writes[1]);

    expect(first?.writes, [writes[0]]);
    queue.batchStored();
    expect(queue.startBatch()?.writes, [writes[1]]);
  });

  test('gives a failed batch again, with what was added since', () {
    final writes = _writes(2);
    final queue = queueWith()
      ..add(writes[0])
      ..startBatch()
      ..add(writes[1])
      ..batchFailed();

    expect(queue.startBatch()?.writes, writes);
  });

  test('drops the oldest past the limit', () {
    final writes = _writes(4);
    final queue = queueWith(maxUnsaved: 2);
    writes.take(2).forEach(queue.add);
    expect(queue.droppedSome, isFalse);

    writes.skip(2).forEach(queue.add);

    expect(queue.droppedSome, isTrue);
    expect(queue.startBatch()?.writes, writes.sublist(2));
  });

  test('never drops one being stored', () {
    final writes = _writes(5);
    final queue = queueWith(maxUnsaved: 3);
    writes.take(2).forEach(queue.add);
    queue.startBatch();
    writes.skip(2).forEach(queue.add);
    queue.batchFailed();

    // The limit counts the batch, so only the newest was left beside it.
    expect(queue.startBatch()?.writes, [writes[0], writes[1], writes[4]]);
  });

  test('says how close it is to the limit: near at seven eighths, and '
      'reached once some are dropped, until a batch is stored', () {
    final queue = queueWith(batchSize: 8, maxUnsaved: 8);
    final limits = [for (final write in _writes(9)) (queue..add(write)).limit];
    expect(limits, [
      ...List.filled(6, UnsavedLimit.farOff),
      ...List.filled(2, UnsavedLimit.near),
      UnsavedLimit.reached,
    ]);

    queue
      ..startBatch()
      ..batchFailed();
    expect(queue.limit, UnsavedLimit.reached);

    queue
      ..startBatch()
      ..batchStored();
    expect(queue.limit, UnsavedLimit.farOff);
  });

  test('says some were dropped until a batch is stored', () {
    final queue = queueWith(maxUnsaved: 1);
    _writes(2).forEach(queue.add);
    queue
      ..startBatch()
      ..batchFailed();
    expect(queue.droppedSome, isTrue);

    queue
      ..startBatch()
      ..batchStored();
    expect(queue.droppedSome, isFalse);
  });
}
