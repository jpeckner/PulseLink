// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:flutter_test/flutter_test.dart';
import 'package:pulselink/data/tracker_service.dart';

/// One call to the log function.
typedef _Logged = ({
  String message,
  String name,
  int level,
  Object? error,
  StackTrace? stackTrace,
});

void main() {
  group('TrackerService', () {
    late List<_Logged> logged;
    late TrackerService tracker;

    setUp(() {
      logged = [];
      tracker = TrackerService(
        log: (message, {required name, required level, error, stackTrace}) =>
            logged.add((
              message: message,
              name: name,
              level: level,
              error: error,
              stackTrace: stackTrace,
            )),
      );
    });

    for (final fatal in [false, true]) {
      test('logs an error (fatal: $fatal) at the SEVERE level, with its '
          'name, error and stack trace', () {
        final error = Exception('channel failed');
        final stackTrace = StackTrace.current;

        tracker.logError(
          'Connecting failed',
          name: 'ble',
          error: error,
          stackTrace: stackTrace,
          fatal: fatal,
        );

        final entry = logged.single;
        expect(entry.message, 'Connecting failed');
        expect(entry.name, 'ble');
        expect(entry.level, 1000);
        expect(entry.error, same(error));
        expect(entry.stackTrace, same(stackTrace));
      });
    }

    test('logs an error without a stack trace', () {
      tracker.logError('Failed', name: 'watch', error: 'reason');

      expect(logged.single.stackTrace, isNull);
    });

    test('logs a normal event at the INFO level, with no error', () {
      tracker.logInfo('The strap disconnected', name: 'ble');

      final entry = logged.single;
      expect(entry.message, 'The strap disconnected');
      expect(entry.name, 'ble');
      expect(entry.level, 800);
      expect(entry.error, isNull);
      expect(entry.stackTrace, isNull);
    });

    test("logs through dart:developer's log by default", () {
      // dart:developer's log can't be observed from a test, so this only
      // checks the default runs without throwing.
      const TrackerService()
        ..logError('Failed', name: 'test', error: 'reason')
        ..logInfo('Noted', name: 'test');
    });
  });
}
