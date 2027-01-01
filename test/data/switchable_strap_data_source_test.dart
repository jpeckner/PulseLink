// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pulselink/data/strap_data_source.dart';
import 'package:pulselink/data/switchable_strap_data_source.dart';
import 'package:pulselink/domain/battery_level.dart';
import 'package:pulselink/domain/heart_rate_sample.dart';
import 'package:pulselink/domain/stored_reading.dart';
import 'package:pulselink/domain/strap_connection_failure.dart';

import '../helpers/beats_per_minute.dart';
import '../helpers/recording_reading_store.dart';
import '../helpers/stub_strap_data_source.dart';

HeartRateSample _sample(int beatsPerMinute) => HeartRateSample.measured(
  beatsPerMinute: beatsPerMinuteOf(beatsPerMinute),
  timestamp: clock.now(),
  skinContact: SkinContact.detected,
);

/// Lets pending sample deliveries arrive: `samples` is asynchronous.
Future<void> _delivered() => Future<void>.delayed(Duration.zero);

void main() {
  group('SwitchableStrapDataSource batteryLevel', () {
    late StubStrapDataSource demo;
    late StubStrapDataSource strap;
    late SwitchableStrapDataSource source;
    late List<BatteryLevel?> levels;

    setUp(() {
      demo = StubStrapDataSource();
      strap = StubStrapDataSource();
      source = SwitchableStrapDataSource(
        demo,
        recorder: recorderFor(RecordingReadingStore()),
      );
      levels = [];
      source.batteryLevel.listen(levels.add);
    });

    tearDown(() => source.dispose());

    test("passes on the current source's level, and becomes unknown on a "
        'switch', () async {
      demo.reportBatteryLevel(BatteryLevel.tryFrom(80));
      await source.switchTo(strap);
      // Nothing from the old source is passed on any more.
      expect(demo.hasBatteryLevelListener, isFalse);
      strap.reportBatteryLevel(BatteryLevel.tryFrom(55));
      await _delivered();
      expect(levels, [
        BatteryLevel.tryFrom(80),
        null,
        BatteryLevel.tryFrom(55),
      ]);
    });

    test('closes on dispose', () async {
      var closed = false;
      source.batteryLevel.listen(null, onDone: () => closed = true);
      await source.dispose();
      expect(closed, isTrue);
    });
  });
  group('SwitchableStrapDataSource connectionLost', () {
    late StubStrapDataSource demo;
    late StubStrapDataSource strap;
    late SwitchableStrapDataSource source;
    late List<StrapConnectionFailure> lost;

    setUp(() {
      demo = StubStrapDataSource();
      strap = StubStrapDataSource();
      source = SwitchableStrapDataSource(
        demo,
        recorder: recorderFor(RecordingReadingStore()),
      );
      lost = [];
      source.connectionLost.listen(lost.add);
    });

    tearDown(() => source.dispose());

    test('passes on lost connections from the current source only', () async {
      await source.switchTo(strap);
      expect(demo.hasConnectionLostListener, isFalse);
      strap.loseConnection(const StrapConnectionFailure.connectionLost());
      await _delivered();
      expect(lost, [const StrapConnectionFailure.connectionLost()]);
    });

    test('closes on dispose', () async {
      var closed = false;
      source.connectionLost.listen(null, onDone: () => closed = true);
      await source.dispose();
      expect(closed, isTrue);
    });
  });
  group('SwitchableStrapDataSource', () {
    late StubStrapDataSource demo;
    late StubStrapDataSource strap;
    late SwitchableStrapDataSource source;
    late List<HeartRateSample> samples;

    setUp(() {
      demo = StubStrapDataSource();
      strap = StubStrapDataSource();
      source = SwitchableStrapDataSource(
        demo,
        recorder: recorderFor(RecordingReadingStore()),
      );
      samples = [];
      source.samples.listen(samples.add);
    });

    tearDown(() => source.dispose());

    test('passes on the initial source: its samples, and starting and '
        'stopping', () async {
      expect(await source.start(), const StrapDataSourceStartResult.started());
      expect(demo.startCount, 1);

      demo.emit(_sample(72));
      await _delivered();
      expect(samples.map(_beatsPerMinute), [72]);

      await source.stop();
      expect(demo.stopCount, 1);
    });

    group('switchTo', () {
      test('passes on the new source from then on, and disposes the old '
          'one', () async {
        await source.switchTo(strap);
        expect(demo.isDisposed, isTrue);
        expect(demo.hasListener, isFalse);

        strap.emit(_sample(80));
        await _delivered();
        expect(samples.map(_beatsPerMinute), [80]);

        expect(
          await source.start(),
          const StrapDataSourceStartResult.started(),
        );
        expect(strap.startCount, 1);
        expect(demo.startCount, 0);
      });

      test("doesn't start the new source", () async {
        await source.switchTo(strap);
        expect(strap.startCount, 0);
      });

      test('cancels a start still in progress on the old source', () async {
        demo.holdStart = true;
        final starting = source.start();
        await source.switchTo(strap);
        expect(await starting, const StrapDataSourceStartResult.cancelled());
      });

      test('keeps the new source even if disposing the old one fails, and '
          'reports the failure', () async {
        final failure = Exception('dispose failed');
        demo.disposeError = failure;
        await expectLater(source.switchTo(strap), throwsA(same(failure)));
        strap.emit(_sample(80));
        await _delivered();
        expect(samples.map(_beatsPerMinute), [80]);
      });

      test('after dispose, disposes the new source instead', () async {
        await source.dispose();
        await source.switchTo(strap);
        expect(strap.isDisposed, isTrue);
        expect(
          await source.start(),
          const StrapDataSourceStartResult.cancelled(),
        );
      });
    });

    group('dispose', () {
      test('disposes the current source and closes samples', () async {
        var closed = false;
        source.samples.listen(null, onDone: () => closed = true);
        await source.dispose();
        expect(demo.isDisposed, isTrue);
        expect(closed, isTrue);
      });

      test('closes samples even if disposing the current source fails, and '
          'reports the failure', () async {
        final failure = Exception('dispose failed');
        demo.disposeError = failure;
        var closed = false;
        source.samples.listen(null, onDone: () => closed = true);
        await expectLater(source.dispose(), throwsA(same(failure)));
        expect(closed, isTrue);
      });

      test(
        'start afterwards is cancelled, without starting anything',
        () async {
          await source.dispose();
          expect(
            await source.start(),
            const StrapDataSourceStartResult.cancelled(),
          );
          expect(demo.startCount, 0);
        },
      );
    });
  });

  group('SwitchableStrapDataSource.empty', () {
    late SwitchableStrapDataSource source;

    setUp(
      () => source = SwitchableStrapDataSource.empty(
        recorder: recorderFor(RecordingReadingStore()),
      ),
    );

    tearDown(() => source.dispose());

    test('reports no strap until a source is switched to', () async {
      expect(await source.start(), const StrapDataSourceStartResult.noStrap());
    });

    test('stopping with no source does nothing', () async {
      await source.stop();
      expect(await source.start(), const StrapDataSourceStartResult.noStrap());
    });

    test('switching to a source passes it on, and starts it from then '
        'on', () async {
      final strap = StubStrapDataSource();
      final samples = <HeartRateSample>[];
      source.samples.listen(samples.add);

      await source.switchTo(strap);
      expect(await source.start(), const StrapDataSourceStartResult.started());
      expect(strap.startCount, 1);
      strap.emit(_sample(64));
      await _delivered();
      expect(samples.map(_beatsPerMinute), [64]);
    });

    test('disposing with no source closes its streams', () async {
      await source.dispose();
      expect(
        await source.start(),
        const StrapDataSourceStartResult.cancelled(),
      );
      await expectLater(source.samples, emitsDone);
    });

    test('clearing goes back to no source, disposing the current one, and '
        'stops passing it on', () async {
      final demo = StubStrapDataSource();
      final samples = <HeartRateSample>[];
      final levels = <BatteryLevel?>[];
      source.samples.listen(samples.add);
      source.batteryLevel.listen(levels.add);
      await source.switchTo(demo);

      await source.clear();
      expect(demo.isDisposed, isTrue);
      expect(demo.hasListener, isFalse);
      expect(await source.start(), const StrapDataSourceStartResult.noStrap());
      expect(samples, isEmpty);
      expect(levels.last, isNull);
    });

    test('clearing after dispose does nothing', () async {
      await source.dispose();
      await source.clear();
      expect(
        await source.start(),
        const StrapDataSourceStartResult.cancelled(),
      );
    });

    test('disposing after a switch disposes the source', () async {
      final strap = StubStrapDataSource();
      await source.switchTo(strap);
      await source.dispose();
      expect(strap.isDisposed, isTrue);
    });
  });

  group('SwitchableStrapDataSource stores', () {
    late RecordingReadingStore store;
    late StubStrapDataSource first;
    late SwitchableStrapDataSource source;

    setUp(() {
      store = RecordingReadingStore();
      first = StubStrapDataSource();
      source = SwitchableStrapDataSource(first, recorder: recorderFor(store));
    });

    tearDown(() => source.dispose());

    List<ConnectionEventKind> kinds() => [
      for (final event in store.events) event.kind,
    ];

    test('each sample from the current source, and when samples start and '
        'stop as it switches', () async {
      final fromFirst = _sample(60);
      final fromStrap = _sample(70);
      first.emit(fromFirst);
      final strap = StubStrapDataSource();
      await source.switchTo(strap);
      strap.emit(fromStrap);
      await pumpEventQueue();

      expect(store.readings, [
        StoredReading(sample: fromFirst),
        StoredReading(sample: fromStrap),
      ]);
      expect(kinds(), [
        ConnectionEventKind.receiving,
        ConnectionEventKind.stopped,
        ConnectionEventKind.receiving,
      ]);
    });

    test('when a connection is lost', () async {
      first
        ..emit(_sample(60))
        ..loseConnection(const StrapConnectionFailure.connectionLost());
      await pumpEventQueue();

      expect(kinds(), [
        ConnectionEventKind.receiving,
        ConnectionEventKind.lost,
      ]);
    });

    for (final (description, stopping) in [
      ('stopping', (SwitchableStrapDataSource source) => source.stop()),
      ('clearing', (SwitchableStrapDataSource source) => source.clear()),
      ('disposing', (SwitchableStrapDataSource source) => source.dispose()),
    ]) {
      test('that samples stopped, on $description', () async {
        first.emit(_sample(60));
        await stopping(source);
        await pumpEventQueue();

        expect(kinds(), [
          ConnectionEventKind.receiving,
          ConnectionEventKind.stopped,
        ]);
      });
    }

    test('samples as wrap rewrote them, for the initial source and each one '
        'switched to', () async {
      HeartRateSample doubled(HeartRateSample sample) => switch (sample) {
        MeasuredHeartRateSample(:final beatsPerMinute) => _sample(
          beatsPerMinute.value * 2,
        ),
        UnavailableHeartRateSample() => sample,
      };
      final wrappedStore = RecordingReadingStore();
      final initial = StubStrapDataSource();
      final wrapped = SwitchableStrapDataSource(
        initial,
        recorder: recorderFor(wrappedStore),
        wrap: (inner) => _MappedSource(inner, doubled),
      );
      addTearDown(wrapped.dispose);
      final passedOn = <HeartRateSample>[];
      wrapped.samples.listen(passedOn.add);

      initial.emit(_sample(25));
      final firstStrap = StubStrapDataSource();
      await wrapped.switchTo(firstStrap);
      firstStrap.emit(_sample(30));
      final secondStrap = StubStrapDataSource();
      await wrapped.switchTo(secondStrap);
      secondStrap.emit(_sample(40));
      await pumpEventQueue();

      int? bpm(HeartRateSample sample) => switch (sample) {
        MeasuredHeartRateSample(:final beatsPerMinute) => beatsPerMinute.value,
        UnavailableHeartRateSample() => null,
      };
      expect(
        [for (final reading in wrappedStore.readings) bpm(reading.sample)],
        [50, 60, 80],
      );
      expect(passedOn.map(bpm), [50, 60, 80]);
    });
  });
}

int? _beatsPerMinute(HeartRateSample sample) => switch (sample) {
  MeasuredHeartRateSample(:final beatsPerMinute) => beatsPerMinute.value,
  UnavailableHeartRateSample() => null,
};

/// [_inner], with each sample mapped through [_map].
class _MappedSource implements StrapDataSource {
  new(this._inner, this._map);

  final StrapDataSource _inner;
  final HeartRateSample Function(HeartRateSample sample) _map;

  @override
  Stream<HeartRateSample> get samples => _inner.samples.map(_map);

  @override
  Stream<StrapConnectionFailure> get connectionLost => _inner.connectionLost;

  @override
  Stream<BatteryLevel?> get batteryLevel => _inner.batteryLevel;

  @override
  Future<StrapDataSourceStartResult> start() => _inner.start();

  @override
  Future<void> stop() => _inner.stop();

  @override
  Future<void> dispose() => _inner.dispose();
}
