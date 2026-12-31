// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:bloc/bloc.dart';
import 'package:pulselink/blocs/debug_override/debug_override_state.dart';
import 'package:pulselink/data/debug/debug_disk_space_store.dart';
import 'package:pulselink/data/debug_override_strap_data_source.dart';

/// Debug and profile builds only. Shows and hides the override buttons, and
/// keeps the override settings in step with them.
class DebugOverrideCubit extends Cubit<DebugOverrideState> {
  /// `onDiskSpaceFreed` is called when the disk stops being faked as full,
  /// to try saving at once. On a real phone, coming back to the app after
  /// freeing space does that.
  new({required this._settings, required this._onDiskSpaceFreed})
    : super(const DebugOverrideState.hidden());

  final DebugOverrideSettings _settings;
  final void Function() _onDiskSpaceFreed;

  /// Shows the buttons, or hides them and turns the override off.
  void toggleVisibility() => _apply(switch (state) {
    DebugOverrideHidden() => DebugOverrideState.shown(_startingOverride()),
    DebugOverrideShown() => const DebugOverrideState.hidden(),
  });

  /// Switches between a strap that can detect skin contact and one that
  /// can't. Does nothing while hidden.
  void toggleSkinContactDetection() {
    switch (state) {
      case final DebugOverrideShown shown:
        _apply(
          shown.copyWith(
            readingOverride: shown.readingOverride.withOtherDetection,
          ),
        );
      case DebugOverrideHidden():
        // No buttons are showing, so there's nothing to switch.
        break;
    }
  }

  /// Moves to the strap's next condition. Does nothing while hidden.
  void cycleCondition() {
    switch (state) {
      case final DebugOverrideShown shown:
        _apply(
          shown.copyWith(
            readingOverride: shown.readingOverride.withNextCondition,
          ),
        );
      case DebugOverrideHidden():
        // No buttons are showing, so there's nothing to cycle.
        break;
    }
  }

  /// Moves to the next disk space to fake: none, close to full, then full.
  /// Does nothing while hidden.
  void cycleDiskSpace() {
    switch (state) {
      case final DebugOverrideShown shown:
        _apply(
          shown.copyWith(
            diskSpace: switch (shown.diskSpace) {
              DiskSpaceOverride.none => DiskSpaceOverride.closeToFull,
              DiskSpaceOverride.closeToFull => DiskSpaceOverride.full,
              DiskSpaceOverride.full => DiskSpaceOverride.none,
            },
          ),
        );
      case DebugOverrideHidden():
        // No buttons are showing, so there's nothing to cycle.
        break;
    }
  }

  /// Matches what the strap last reported, so revealing the buttons doesn't
  /// change what's on screen. A strap that hasn't said yet is treated as one
  /// that can detect skin contact, like the demo source.
  ReadingOverride _startingOverride() => switch (_settings.reportedDetection) {
    SkinContactDetection.notSupported =>
      const ReadingOverride.nonDetectingStrap(
        NonDetectingStrapCondition.normal,
      ),
    SkinContactDetection.supported || null =>
      const ReadingOverride.detectingStrap(DetectingStrapCondition.normal),
  };

  void _apply(DebugOverrideState next) {
    if (isClosed) {
      return;
    }
    final wasFull = _isFull(_settings.diskSpace);
    // The override is always derived from the state, never set apart
    // from it, so hiding the buttons can't leave an override running.
    _settings
      ..readingOverride = switch (next) {
        DebugOverrideHidden() => null,
        DebugOverrideShown(:final readingOverride) => readingOverride,
      }
      ..diskSpace = switch (next) {
        DebugOverrideHidden() => DiskSpaceOverride.none,
        DebugOverrideShown(:final diskSpace) => diskSpace,
      };
    emit(next);
    if (wasFull && !_isFull(_settings.diskSpace)) {
      _onDiskSpaceFreed();
    }
  }

  static bool _isFull(DiskSpaceOverride diskSpace) => switch (diskSpace) {
    DiskSpaceOverride.none || DiskSpaceOverride.closeToFull => false,
    DiskSpaceOverride.full => true,
  };
}
