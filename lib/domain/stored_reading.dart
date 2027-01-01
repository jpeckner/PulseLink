// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:pulselink/domain/heart_rate_sample.dart';

part 'stored_reading.freezed.dart';

/// A heart-rate sample, as stored on the device.
///
/// Nothing here says where it came from. Release builds only ever store a
/// strap's readings. Debug and profile builds mark their demo data apart,
/// in tables only debug-only code creates and writes to
/// (`DebugDemoMarker`), so a release build has no way to store demo data at
/// all.
@freezed
abstract class StoredReading with _$StoredReading {
  const factory({
    /// The sample. Read back from storage, its timestamp is in UTC.
    required HeartRateSample sample,
  }) = _StoredReading;
}

/// Why readings can't be stored. They're kept in memory until they can
/// be.
enum ReadingStorageProblem {
  /// The phone has no room left, even after trying to make room.
  full,

  /// Something that shouldn't happen, such as the database not opening.
  failed,
}

/// What happened to the stream of readings, so the history can say why
/// readings stop or start.
enum ConnectionEventKind {
  /// Readings started arriving.
  receiving,

  /// Readings stopped because the connection failed, such as the strap
  /// dropping or Bluetooth being switched off.
  lost,

  /// Readings stopped because the user switched to another strap, or to or
  /// from demo data.
  stopped,
}

/// A change in whether readings are arriving, as stored on the device. Like
/// [StoredReading], it doesn't say where they came from.
@freezed
abstract class ConnectionEvent with _$ConnectionEvent {
  const factory({
    /// When it happened. Read back from storage, it's in UTC.
    required DateTime occurredAt,
    required ConnectionEventKind kind,
  }) = _ConnectionEvent;
}
