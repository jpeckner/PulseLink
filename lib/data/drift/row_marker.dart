// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:pulselink/data/drift/pulselink_database.dart';

/// Writes more rows about a row just inserted, given its ID, in the same
/// transaction, so the two are stored together or not at all.
typedef RowWrite = Future<void> Function(PulseLinkDatabase database, int id);

/// Adds rows alongside each reading or connection event `DriftReadingStore`
/// stores.
///
/// Debug and profile builds pass one, `DebugDemoMarker` (in debug/), to mark
/// demo data. Release builds pass none, so no release code creates or
/// writes to the tables it uses.
abstract interface class RowMarker {
  /// What to write with a reading about to be stored, or null for nothing.
  /// Asked when the reading is handed to the store, before anything is
  /// written, so it answers for the moment the reading arrived.
  RowWrite? forReading();

  /// As [forReading], for a connection event.
  RowWrite? forConnectionEvent();
}
