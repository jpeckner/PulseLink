// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pulselink/data/drift/debug/debug_demo_marker.dart';
import 'package:pulselink/data/drift/debug/debug_demo_readings.dart';
import 'package:pulselink/data/drift/drift_reading_store.dart';
import 'package:pulselink/data/drift/pulselink_database.dart';
import 'package:pulselink/data/reading_store.dart';
import 'package:pulselink/domain/debug/heart_rate_source.dart';
import 'package:pulselink/domain/heart_rate_sample.dart';
import 'package:pulselink/domain/stored_reading.dart';

import '../../../helpers/beats_per_minute.dart';
import '../../../helpers/recording_reading_store.dart';
import '../../../helpers/recording_tracker_service.dart';

final _start = DateTime.utc(2026, 12, 23, 9);

DateTime _at(int seconds) => _start.add(Duration(seconds: seconds));

void main() {
  late PulseLinkDatabase database;
  late RecordingTrackerService tracker;
  late DebugDemoReadings demoReadings;
  late DriftReadingStore store;
  var heartRateSource = HeartRateSource.strap;

  setUp(() {
    database = PulseLinkDatabase(NativeDatabase.memory());
    tracker = RecordingTrackerService();
    demoReadings = DebugDemoReadings(database: database, tracker: tracker);
    heartRateSource = HeartRateSource.strap;
    store = DriftReadingStore(
      database: database,
      tracker: tracker,
      marker: DebugDemoMarker(heartRateSource: () => heartRateSource),
    );
  });

  tearDown(() => database.close());

  Future<void> add(int seconds, HeartRateSource source) async {
    heartRateSource = source;
    final result = await store.addReading(
      StoredReading(
        sample: HeartRateSample.measured(
          beatsPerMinute: beatsPerMinuteOf(72),
          timestamp: _at(seconds),
          skinContact: SkinContact.detected,
        ),
      ),
    );
    expect(result, ReadingStoreResult.done);
  }

  Future<bool> anyBetween(int from, int to) =>
      demoReadings.anyBetween(from: _at(from), to: _at(to));

  test('finds none before any demo data was ever stored', () async {
    await add(0, HeartRateSource.strap);
    expect(await anyBetween(0, 10), isFalse);
    expect(tracker.errors, isEmpty);
  });

  test('finds demo readings only in the range asked for, among those of a '
      'strap', () async {
    await add(0, HeartRateSource.strap);
    await add(5, HeartRateSource.demo);
    await add(9, HeartRateSource.strap);

    expect(await anyBetween(0, 10), isTrue);
    // From is included, and to isn't.
    expect(await anyBetween(5, 6), isTrue);
    expect(await anyBetween(0, 5), isFalse);
    expect(await anyBetween(6, 10), isFalse);
  });

  test('leaves out demo readings with no heart rate, which the chart does '
      'not draw', () async {
    heartRateSource = HeartRateSource.demo;
    final result = await store.addReading(
      StoredReading(
        sample: HeartRateSample.unavailable(
          timestamp: _start,
          reason: HeartRateUnavailableReason.noSkinContact,
        ),
      ),
    );
    expect(result, ReadingStoreResult.done);
    expect(await anyBetween(0, 10), isFalse);
  });

  test("says there's demo data, and reports it, when it can't tell", () async {
    await add(0, HeartRateSource.demo);
    await database.customStatement('ALTER TABLE readings RENAME TO gone');

    expect(await anyBetween(0, 10), isTrue);
    expect(tracker.errors.single.fatal, isFalse);
  });
}
