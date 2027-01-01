// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:clock/clock.dart';

/// Whether something done at most once [every] so often is due again: it
/// was [last] done at least that long ago, or, if that's null, never.
///
/// A clock set back to before [last] counts as due, so the work can't stall
/// until the clock catches up.
bool isDue({required DateTime? last, required Duration every}) {
  if (last == null) {
    return true;
  }
  final now = clock.now();
  return now.isBefore(last) || now.difference(last) >= every;
}
