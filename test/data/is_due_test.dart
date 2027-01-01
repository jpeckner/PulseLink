// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pulselink/data/is_due.dart';

void main() {
  group('isDue', () {
    final last = DateTime.utc(2026, 12, 31, 12);
    const every = Duration(minutes: 15);

    bool isDueAt(DateTime now, {required DateTime? last}) =>
        withClock(Clock.fixed(now), () => isDue(last: last, every: every));

    test('when never done', () {
      expect(isDueAt(last, last: null), isTrue);
    });

    test('not until the whole interval has passed', () {
      const justUnder = Duration(minutes: 14, seconds: 59);
      expect(isDueAt(last, last: last), isFalse);
      expect(isDueAt(last.add(justUnder), last: last), isFalse);
      expect(isDueAt(last.add(every), last: last), isTrue);
      expect(isDueAt(last.add(every * 2), last: last), isTrue);
    });

    test('when the clock is set back to before it was last done', () {
      const second = Duration(seconds: 1);
      expect(isDueAt(last.subtract(second), last: last), isTrue);
    });
  });
}
