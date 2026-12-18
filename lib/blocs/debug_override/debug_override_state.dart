// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:pulselink/data/debug/debug_disk_space_store.dart';
import 'package:pulselink/data/debug_override_strap_data_source.dart';

part 'debug_override_state.freezed.dart';

/// Whether the debug override buttons are showing, and which override they
/// apply. There's no "hidden but overriding" case: hidden always means samples
/// pass through untouched.
@freezed
sealed class DebugOverrideState with _$DebugOverrideState {
  /// The buttons are hidden and samples pass through untouched.
  const factory hidden() = DebugOverrideHidden;

  /// The buttons are showing, [readingOverride] is applied to every sample,
  /// and the reading store fakes [diskSpace].
  const factory shown(
    ReadingOverride readingOverride, {
    @Default(DiskSpaceOverride.none) DiskSpaceOverride diskSpace,
  }) = DebugOverrideShown;
}
