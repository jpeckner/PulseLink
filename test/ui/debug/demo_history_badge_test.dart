// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulselink/blocs/readings_chart/readings_chart_state.dart';
import 'package:pulselink/data/drift/debug/debug_demo_readings.dart';
import 'package:pulselink/domain/heart_rate_history.dart';
import 'package:pulselink/ui/debug/demo_history_badge.dart';

final _now = DateTime.utc(2026, 12, 23, 9);

/// Answers when the test does.
class _FakeDemoReadings implements DemoReadings {
  final asked = <({DateTime from, DateTime to, Completer<bool> answer})>[];

  @override
  Future<bool> anyBetween({required DateTime from, required DateTime to}) {
    final answer = Completer<bool>();
    asked.add((from: from, to: to, answer: answer));
    return answer.future;
  }
}

void main() {
  late _FakeDemoReadings demoReadings;

  setUp(() => demoReadings = _FakeDemoReadings());

  ReadingsChartState stateOf(ChartRange range, ReadingsChartContent content) =>
      ReadingsChartState(
        range: range,
        from: _now.subtract(range.length),
        to: _now,
        isLatest: true,
        canShowEarlier: true,
        content: content,
      );

  final loaded = ReadingsChartContent.loaded(
    HeartRateHistory.between(
      before: null,
      after: null,
      spans: const [],
      events: const [],
    ),
  );

  Future<void> pumpBadge(WidgetTester tester, ReadingsChartState state) =>
      // In an app bar, as in the app: its chip needs a Material ancestor.
      tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            appBar: AppBar(
              actions: [
                DemoHistoryBadge(demoReadings: demoReadings, state: state),
              ],
            ),
          ),
        ),
      );

  Future<void> answer(
    WidgetTester tester,
    int index, {
    required bool any,
  }) async {
    demoReadings.asked[index].answer.complete(any);
    // One for the answer to arrive, and one to draw it.
    await tester.pump();
    await tester.pump();
  }

  testWidgets('says Demo once the chart shows demo data', (tester) async {
    await pumpBadge(tester, stateOf(ChartRange.hour, const .loading()));
    expect(demoReadings.asked, isEmpty);

    await pumpBadge(tester, stateOf(ChartRange.hour, loaded));
    expect(
      demoReadings.asked.single.from,
      _now.subtract(ChartRange.hour.length),
    );
    expect(demoReadings.asked.single.to, _now);
    expect(find.text('Demo'), findsNothing);

    await answer(tester, 0, any: true);
    expect(find.text('Demo'), findsOneWidget);
  });

  testWidgets('goes when the chart moves to readings of a strap, staying '
      'until that is known', (tester) async {
    await pumpBadge(tester, stateOf(ChartRange.day, loaded));
    await answer(tester, 0, any: true);

    await pumpBadge(tester, stateOf(ChartRange.hour, const .loading()));
    expect(find.text('Demo'), findsOneWidget);
    await pumpBadge(tester, stateOf(ChartRange.hour, loaded));
    expect(find.text('Demo'), findsOneWidget);

    await answer(tester, 1, any: false);
    expect(find.text('Demo'), findsNothing);
  });

  testWidgets('ignores an answer about what the chart no longer shows', (
    tester,
  ) async {
    await pumpBadge(tester, stateOf(ChartRange.day, loaded));
    await pumpBadge(tester, stateOf(ChartRange.hour, loaded));
    await answer(tester, 1, any: false);
    await answer(tester, 0, any: true);
    expect(find.text('Demo'), findsNothing);
  });

  testWidgets('shows nothing while the chart failed to load', (tester) async {
    await pumpBadge(tester, stateOf(ChartRange.hour, loaded));
    await answer(tester, 0, any: true);
    await pumpBadge(tester, stateOf(ChartRange.hour, const .failed()));
    expect(find.text('Demo'), findsNothing);
    expect(demoReadings.asked, hasLength(1));
  });

  testWidgets('an answer after it is gone changes nothing', (tester) async {
    await pumpBadge(tester, stateOf(ChartRange.hour, loaded));
    await tester.pumpWidget(const SizedBox());
    await answer(tester, 0, any: true);
    expect(find.text('Demo'), findsNothing);
  });
}
