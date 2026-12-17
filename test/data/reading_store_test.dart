// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:flutter_test/flutter_test.dart';
import 'package:pulselink/data/reading_store.dart';

void main() {
  test('isStorageFull is true only for storageFull', () {
    expect(
      {
        for (final result in ReadingStoreResult.values)
          result: result.isStorageFull,
      },
      {
        ReadingStoreResult.done: false,
        ReadingStoreResult.storageFull: true,
        ReadingStoreResult.failed: false,
      },
    );
  });
}
