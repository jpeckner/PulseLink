// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pulselink/blocs/debug_override/debug_override_cubit.dart';
import 'package:pulselink/blocs/debug_override/debug_override_state.dart';
import 'package:pulselink/data/debug/debug_disk_space_store.dart';
import 'package:pulselink/data/debug_override_strap_data_source.dart';
import 'package:pulselink/domain/heart_rate_sample.dart';

import '../helpers/beats_per_minute.dart';
import '../helpers/stub_strap_data_source.dart';

const ReadingOverride Function(DetectingStrapCondition condition) _detecting =
    ReadingOverride.detectingStrap;
const ReadingOverride Function(NonDetectingStrapCondition condition)
_nonDetecting = ReadingOverride.nonDetectingStrap;

DebugOverrideState _shown(ReadingOverride readingOverride) =>
    DebugOverrideState.shown(readingOverride);

void main() {
  group('DebugOverrideCubit', () {
    late StubStrapDataSource inner;
    late DebugOverrideSettings settings;
    late int timesFreed;

    setUp(() {
      inner = StubStrapDataSource();
      settings = DebugOverrideSettings();
      timesFreed = 0;
      settings.wrap(inner).samples.listen((_) {});
    });

    DebugOverrideCubit build() => DebugOverrideCubit(
      settings: settings,
      onDiskSpaceFreed: () => timesFreed++,
    );

    void emitMeasured(SkinContact skinContact) => inner.emit(
      HeartRateSample.measured(
        beatsPerMinute: beatsPerMinuteOf(72),
        timestamp: DateTime(2026, 11, 11),
        skinContact: skinContact,
      ),
    );

    test('starts hidden, with no override', () {
      expect(build().state, const DebugOverrideState.hidden());
      expect(settings.readingOverride, isNull);
    });

    group('revealing matches the strap, so nothing on screen changes', () {
      blocTest<DebugOverrideCubit, DebugOverrideState>(
        'a strap that detects skin contact',
        build: build,
        setUp: () => emitMeasured(SkinContact.detected),
        act: (cubit) => cubit.toggleVisibility(),
        expect: () => [_shown(_detecting(DetectingStrapCondition.normal))],
      );

      blocTest<DebugOverrideCubit, DebugOverrideState>(
        "a strap that can't detect skin contact",
        build: build,
        setUp: () => emitMeasured(SkinContact.notSupported),
        act: (cubit) => cubit.toggleVisibility(),
        expect: () => [
          _shown(_nonDetecting(NonDetectingStrapCondition.normal)),
        ],
      );

      blocTest<DebugOverrideCubit, DebugOverrideState>(
        'a strap that has not said yet is treated as detecting',
        build: build,
        act: (cubit) => cubit.toggleVisibility(),
        expect: () => [_shown(_detecting(DetectingStrapCondition.normal))],
      );
    });

    blocTest<DebugOverrideCubit, DebugOverrideState>(
      'cycling conditions applies each one to the source',
      build: build,
      act: (cubit) {
        cubit.toggleVisibility();
        for (final condition in [
          DetectingStrapCondition.stale,
          DetectingStrapCondition.noSkinContact,
          DetectingStrapCondition.zeroBeatsPerMinute,
          DetectingStrapCondition.implausibleBeatsPerMinute,
          DetectingStrapCondition.normal,
        ]) {
          cubit.cycleCondition();
          expect(settings.readingOverride, _detecting(condition));
        }
      },
      skip: 1,
      expect: () => [
        _shown(_detecting(DetectingStrapCondition.stale)),
        _shown(_detecting(DetectingStrapCondition.noSkinContact)),
        _shown(_detecting(DetectingStrapCondition.zeroBeatsPerMinute)),
        _shown(_detecting(DetectingStrapCondition.implausibleBeatsPerMinute)),
        _shown(_detecting(DetectingStrapCondition.normal)),
      ],
    );

    blocTest<DebugOverrideCubit, DebugOverrideState>(
      'a non-detecting strap never offers no skin contact',
      build: build,
      act: (cubit) => cubit
        ..toggleVisibility()
        ..toggleSkinContactDetection()
        ..cycleCondition()
        ..cycleCondition()
        ..cycleCondition()
        ..cycleCondition(),
      skip: 2,
      expect: () => [
        _shown(_nonDetecting(NonDetectingStrapCondition.stale)),
        _shown(_nonDetecting(NonDetectingStrapCondition.zeroBeatsPerMinute)),
        _shown(
          _nonDetecting(NonDetectingStrapCondition.implausibleBeatsPerMinute),
        ),
        _shown(_nonDetecting(NonDetectingStrapCondition.normal)),
      ],
    );

    blocTest<DebugOverrideCubit, DebugOverrideState>(
      'switching strap keeps a shared condition',
      build: build,
      act: (cubit) => cubit
        ..toggleVisibility()
        ..cycleCondition()
        ..toggleSkinContactDetection()
        ..toggleSkinContactDetection(),
      skip: 2,
      expect: () => [
        _shown(_nonDetecting(NonDetectingStrapCondition.stale)),
        _shown(_detecting(DetectingStrapCondition.stale)),
      ],
      verify: (_) => expect(
        settings.readingOverride,
        _detecting(DetectingStrapCondition.stale),
      ),
    );

    blocTest<DebugOverrideCubit, DebugOverrideState>(
      'switching strap from no skin contact goes to normal',
      build: build,
      act: (cubit) => cubit
        ..toggleVisibility()
        ..cycleCondition()
        ..cycleCondition()
        ..toggleSkinContactDetection(),
      skip: 3,
      expect: () => [_shown(_nonDetecting(NonDetectingStrapCondition.normal))],
    );

    blocTest<DebugOverrideCubit, DebugOverrideState>(
      'hiding the buttons turns the override off',
      build: build,
      act: (cubit) => cubit
        ..toggleVisibility()
        ..toggleSkinContactDetection()
        ..cycleCondition()
        ..toggleVisibility(),
      skip: 3,
      expect: () => [const DebugOverrideState.hidden()],
      verify: (_) => expect(settings.readingOverride, isNull),
    );

    blocTest<DebugOverrideCubit, DebugOverrideState>(
      'the buttons do nothing while hidden',
      build: build,
      act: (cubit) => cubit
        ..cycleCondition()
        ..toggleSkinContactDetection(),
      expect: () => <DebugOverrideState>[],
      verify: (_) => expect(settings.readingOverride, isNull),
    );

    group('disk space', () {
      blocTest<DebugOverrideCubit, DebugOverrideState>(
        'cycles none, close to full and full, and the store fakes it',
        build: build,
        act: (cubit) => cubit
          ..toggleVisibility()
          ..cycleDiskSpace()
          ..cycleDiskSpace(),
        skip: 1,
        expect: () => [
          DebugOverrideState.shown(
            _detecting(DetectingStrapCondition.normal),
            diskSpace: DiskSpaceOverride.closeToFull,
          ),
          DebugOverrideState.shown(
            _detecting(DetectingStrapCondition.normal),
            diskSpace: DiskSpaceOverride.full,
          ),
        ],
        verify: (_) => expect(settings.diskSpace, DiskSpaceOverride.full),
      );

      blocTest<DebugOverrideCubit, DebugOverrideState>(
        'goes from full back to none',
        build: build,
        act: (cubit) => cubit
          ..toggleVisibility()
          ..cycleDiskSpace()
          ..cycleDiskSpace()
          ..cycleDiskSpace(),
        skip: 3,
        expect: () => [
          DebugOverrideState.shown(_detecting(DetectingStrapCondition.normal)),
        ],
        verify: (_) => expect(settings.diskSpace, DiskSpaceOverride.none),
      );

      blocTest<DebugOverrideCubit, DebugOverrideState>(
        'stays as the other buttons change the strap',
        build: build,
        act: (cubit) => cubit
          ..toggleVisibility()
          ..cycleDiskSpace()
          ..cycleCondition()
          ..toggleSkinContactDetection(),
        skip: 3,
        expect: () => [
          DebugOverrideState.shown(
            _nonDetecting(NonDetectingStrapCondition.stale),
            diskSpace: DiskSpaceOverride.closeToFull,
          ),
        ],
      );

      blocTest<DebugOverrideCubit, DebugOverrideState>(
        'goes back to none when the buttons are hidden',
        build: build,
        act: (cubit) => cubit
          ..toggleVisibility()
          ..cycleDiskSpace()
          ..toggleVisibility(),
        skip: 2,
        expect: () => [const DebugOverrideState.hidden()],
        verify: (_) => expect(settings.diskSpace, DiskSpaceOverride.none),
      );

      test('says space was freed only when it stops being full, by the '
          'button or by hiding the buttons', () {
        final cubit = build()
          ..toggleVisibility()
          ..cycleCondition()
          // Close to full, then full.
          ..cycleDiskSpace()
          ..cycleDiskSpace()
          ..cycleCondition();
        expect(timesFreed, 0);

        cubit.cycleDiskSpace();
        expect(timesFreed, 1);

        cubit
          ..cycleDiskSpace()
          ..cycleDiskSpace()
          ..toggleVisibility();
        expect(timesFreed, 2);

        // Hidden while only close to full: nothing was freed.
        cubit
          ..toggleVisibility()
          ..cycleDiskSpace()
          ..toggleVisibility();
        expect(timesFreed, 2);
      });

      blocTest<DebugOverrideCubit, DebugOverrideState>(
        'does nothing while hidden',
        build: build,
        act: (cubit) => cubit.cycleDiskSpace(),
        expect: () => <DebugOverrideState>[],
      );
    });

    test('does nothing after close', () async {
      final cubit = build();
      await cubit.close();
      cubit
        ..toggleVisibility()
        ..toggleSkinContactDetection()
        ..cycleCondition();
      expect(cubit.state, const DebugOverrideState.hidden());
      expect(settings.readingOverride, isNull);
    });
  });
}
