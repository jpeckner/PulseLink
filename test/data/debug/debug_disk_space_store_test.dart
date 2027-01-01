// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:flutter_test/flutter_test.dart';
import 'package:pulselink/data/debug/debug_disk_space_store.dart';
import 'package:pulselink/data/reading_store.dart';
import 'package:pulselink/domain/heart_rate_history.dart';
import 'package:pulselink/domain/heart_rate_sample.dart';
import 'package:pulselink/domain/stored_reading.dart';

import '../../helpers/beats_per_minute.dart';
import '../../helpers/recording_reading_store.dart';

final _at = DateTime.utc(2026, 12, 18, 9);

StoredReading _reading() => StoredReading(
  sample: HeartRateSample.measured(
    beatsPerMinute: beatsPerMinuteOf(70),
    timestamp: _at,
    skinContact: SkinContact.detected,
  ),
);

void main() {
  group('DebugDiskSpaceStore', () {
    late RecordingReadingStore inner;
    late DiskSpaceOverride diskSpace;
    late DebugDiskSpaceStore store;

    setUp(() {
      inner = RecordingReadingStore();
      diskSpace = DiskSpaceOverride.none;
      store = DebugDiskSpaceStore(inner, diskSpace: () => diskSpace);
    });

    test('passes writes through to the real store with no override', () async {
      expect(await store.addReading(_reading()), ReadingStoreResult.done);
      expect(inner.readings, [_reading()]);
    });

    test('answers writes as storage full, writing nothing, while faking a '
        'full disk', () async {
      diskSpace = DiskSpaceOverride.full;

      expect(
        await store.addReading(_reading()),
        ReadingStoreResult.storageFull,
      );
      expect(inner.batches, isEmpty);

      diskSpace = DiskSpaceOverride.none;
      expect(await store.addReading(_reading()), ReadingStoreResult.done);
      expect(inner.readings, [_reading()]);
    });

    test('passes writes through while faking close to full, which still '
        'has room', () async {
      diskSpace = DiskSpaceOverride.closeToFull;

      expect(await store.addReading(_reading()), ReadingStoreResult.done);
      expect(inner.readings, [_reading()]);
    });

    test('passes reads and deletes through, even while faking a full '
        'disk', () async {
      diskSpace = DiskSpaceOverride.full;
      final _ = await inner.addReading(_reading());

      expect(
        await store.readingsBetween(
          from: _at,
          to: _at.add(const Duration(seconds: 1)),
        ),
        ReadingStoreQuery<StoredReading>.loaded([_reading()]),
      );
      final minute = HeartRateSpan.reading(
        MeasuredHeartRateSample(
          beatsPerMinute: beatsPerMinuteOf(72),
          timestamp: _at,
          skinContact: SkinContact.detected,
        ),
      );
      inner.minutes.add(minute);
      expect(
        await store.heartRateByMinute(
          from: _at,
          to: _at.add(const Duration(minutes: 1)),
        ),
        ReadingStoreQuery<HeartRateSpan>.loaded([minute]),
      );
      expect(
        await store.firstHeartRateFrom(_at),
        ReadingStoreQuery<DateTime>.loaded([_at]),
      );
      expect(
        await store.lastHeartRateBefore(_at.add(const Duration(seconds: 1))),
        ReadingStoreQuery<DateTime>.loaded([_at]),
      );
      expect(await store.deleteBefore(_at), ReadingStoreResult.done);
      expect(inner.deletedBefore, [_at]);
    });
  });
}
