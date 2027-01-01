// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:pulselink/data/watch/debug/demo_watch.dart';
import 'package:pulselink/data/watch/debug/demo_watch_api.pigeon.dart';
import 'package:pulselink/domain/debug/heart_rate_source.dart';

import '../../../helpers/recording_tracker_service.dart';

class _MockDemoWatchApi extends Mock implements DemoWatchApi;

void main() {
  late _MockDemoWatchApi api;
  late RecordingTrackerService tracker;
  late PigeonDemoWatch watch;

  setUpAll(() => registerFallbackValue(DemoWatchHeartRateSource.strap));

  setUp(() {
    api = _MockDemoWatchApi();
    tracker = RecordingTrackerService();
    watch = PigeonDemoWatch(tracker: tracker, api: api);
    when(() => api.showHeartRateSource(any())).thenAnswer((_) async {});
  });

  for (final (source, sent) in [
    (HeartRateSource.strap, DemoWatchHeartRateSource.strap),
    (HeartRateSource.demo, DemoWatchHeartRateSource.demo),
  ]) {
    test('sends ${source.name} to the watch', () async {
      await watch.show(source);
      verify(() => api.showHeartRateSource(sent)).called(1);
      expect(tracker.errors, isEmpty);
    });
  }

  test('reports a platform channel failure, as non-fatal, rather than '
      'throwing', () async {
    final error = PlatformException(code: 'channel-error');
    when(() => api.showHeartRateSource(any())).thenThrow(error);

    await watch.show(HeartRateSource.demo);

    expect(
      tracker.errors.single.message,
      "Couldn't tell the watch where the heart rate comes from",
    );
    expect(tracker.errors.single.error, same(error));
    expect(tracker.errors.single.fatal, isFalse);
  });
}
