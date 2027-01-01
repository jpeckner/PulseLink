// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulselink/domain/heart_rate_history.dart';
import 'package:pulselink/domain/heart_rate_sample.dart';
import 'package:pulselink/domain/stored_reading.dart';
import 'package:pulselink/l10n/l10n.dart';
import 'package:pulselink/ui/history/heart_rate_chart.dart';
import 'package:pulselink/ui/history/history_screen.dart';

import '../helpers/average_heart_rate.dart';
import '../helpers/beats_per_minute.dart';
import '../helpers/english.dart';
import '../helpers/recording_reading_store.dart';
import '../helpers/stub_app_settings.dart';

/// Not on a mark of the time axis, so each of its labels is well inside.
final _now = DateTime(2026, 12, 23, 10, 7);

void main() {
  group('HistoryScreen', () {
    late RecordingReadingStore store;

    setUp(() => store = RecordingReadingStore());

    DateTime ago(Duration time) => _now.subtract(time);

    void addReading(Duration before, int bpm) => store.readings.add(
      StoredReading(
        sample: HeartRateSample.measured(
          beatsPerMinute: beatsPerMinuteOf(bpm),
          timestamp: ago(before).toUtc(),
          skinContact: SkinContact.detected,
        ),
      ),
    );

    /// A run of three readings, a gap of nine minutes when the connection
    /// was lost, then one reading.
    void addReadingsWithGap() {
      addReading(const Duration(minutes: 40), 60);
      addReading(const Duration(minutes: 40) - const Duration(seconds: 1), 64);
      addReading(const Duration(minutes: 40) - const Duration(seconds: 2), 62);
      store.events.add(
        ConnectionEvent(
          occurredAt: ago(const Duration(minutes: 39)).toUtc(),
          kind: ConnectionEventKind.lost,
        ),
      );
      addReading(const Duration(minutes: 31), 120);
    }

    Future<void> inClock(Future<void> Function() body) =>
        withClock(Clock.fixed(_now), body);

    Future<void> pumpScreen(WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: pulseLinkLocalizationsDelegates,
          home: HistoryScreen(store: store, appSettings: StubAppSettings()),
        ),
      );
      await tester.pump();
    }

    LineChartData chart(WidgetTester tester) =>
        tester.widget<LineChart>(find.byType(LineChart)).data;

    testWidgets('shows progress until the store answers', (tester) async {
      await inClock(() async {
        final answer = store.queryGate = Completer<void>();
        await pumpScreen(tester);
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        expect(find.text(english.disclaimer), findsOneWidget);

        answer.complete();
        await tester.pump();
        await tester.pump();
        expect(find.byType(CircularProgressIndicator), findsNothing);
      });
    });

    testWidgets('draws a line for each run, a dot for a lone reading, and '
        'nothing across the gap but shading', (tester) async {
      await inClock(() async {
        addReadingsWithGap();
        await pumpScreen(tester);

        final data = chart(tester);
        expect(
          [
            for (final line in data.lineBarsData)
              [for (final spot in line.spots) spot.y],
          ],
          [
            [60, 64, 62],
            [120],
          ],
        );
        expect(
          [for (final line in data.lineBarsData) line.dotData.show],
          [false, true],
        );
        expect(data.betweenBarsData, isEmpty);
        final gap = data.rangeAnnotations.verticalRangeAnnotations.single;
        expect(gap.x1, data.lineBarsData.first.spots.last.x);
        expect(gap.x2, data.lineBarsData.last.spots.first.x);
        expect(data.maxX, const Duration(hours: 1).inMilliseconds);
        expect((data.minY, data.maxY), (40, 140));
        expect(
          find.bySemanticsLabel(english.chartLabel(60, 120)),
          findsOneWidget,
        );
      });
    });

    testWidgets('lists each gap, with why and when', (tester) async {
      await inClock(() async {
        addReadingsWithGap();
        await pumpScreen(tester);

        expect(find.text(english.gapsTitle), findsOneWidget);
        expect(find.text(english.gapConnectionLost), findsOneWidget);
        expect(
          find.text(
            english.gapTimes(
              DateTime(2026, 12, 23, 9, 27, 2),
              DateTime(2026, 12, 23, 9, 36),
            ),
          ),
          findsOneWidget,
        );
      });
    });

    testWidgets('shades a gap that crosses each edge only up to it, and '
        'lists it', (tester) async {
      await inClock(() async {
        // Two hours ago to half an hour ago is the gap on the left; then, an
        // hour back, it's the one on the right.
        addReading(const Duration(minutes: 110), 60);
        addReading(const Duration(minutes: 30), 120);
        await pumpScreen(tester);
        final listed = find.text(
          english.gapTimes(
            DateTime(2026, 12, 23, 8, 17),
            DateTime(2026, 12, 23, 9, 37),
          ),
        );

        final latest = chart(tester);
        final left = latest.rangeAnnotations.verticalRangeAnnotations.single;
        expect(left.x1, 0);
        expect(left.x2, latest.lineBarsData.single.spots.single.x);
        expect(listed, findsOneWidget);

        await tester.tap(find.byTooltip(english.earlierTooltip));
        await tester.pump();
        await tester.pump();
        final earlier = chart(tester);
        final right = earlier.rangeAnnotations.verticalRangeAnnotations.single;
        expect(right.x1, earlier.lineBarsData.single.spots.single.x);
        expect(right.x2, earlier.maxX);
        expect(listed, findsOneWidget);
      });
    });

    testWidgets('gives the dates of a gap that started on another day, even '
        'on an hour', (tester) async {
      await inClock(() async {
        addReading(const Duration(days: 2), 60);
        addReading(const Duration(minutes: 30), 120);
        await pumpScreen(tester);

        expect(
          find.text(
            english.gapTimesWithDate(
              DateTime(2026, 12, 21, 10, 7),
              DateTime(2026, 12, 23, 9, 37),
            ),
          ),
          findsOneWidget,
        );
      });
    });

    testWidgets('marks every 15 minutes of an hour, in local time', (
      tester,
    ) async {
      await inClock(() async {
        addReadingsWithGap();
        await pumpScreen(tester);

        final box = tester.getRect(find.byType(LineChart));
        final lines = chart(tester).extraLinesData.verticalLines;
        for (final (index, (hour, minute)) in [
          (9, 15),
          (9, 30),
          (9, 45),
          (10, 0),
        ].indexed) {
          final label = find.text(
            english.chartHourTick(DateTime(2026, 12, 23, hour, minute)),
          );
          // Under its line. The heart rates take the first 40.
          final place = lines[index].x / chart(tester).maxX;
          expect(
            tester.getCenter(label).dx,
            closeTo(box.left + 40 + place * (box.width - 40), 0.5),
          );
        }
      });
    });

    testWidgets('draws a day by the minute, with a band from lowest to '
        'highest', (tester) async {
      await inClock(() async {
        store.minutes.addAll([
          for (final minutes in [600, 599])
            HeartRateSpan(
              firstAt: ago(Duration(minutes: minutes)).toUtc(),
              lastAt: ago(
                Duration(minutes: minutes) - const Duration(seconds: 59),
              ).toUtc(),
              lowest: beatsPerMinuteOf(60),
              average: averageHeartRateOf(70.4),
              highest: beatsPerMinuteOf(80),
            ),
        ]);
        await pumpScreen(tester);
        expect(find.text(english.noReadingsTitle), findsOneWidget);

        await tester.tap(find.text(english.dayRange));
        await tester.pump();
        await tester.pump();

        final data = chart(tester);
        expect(
          [for (final line in data.lineBarsData) line.show],
          [true, false, false],
        );
        expect(
          [
            for (final line in data.lineBarsData)
              [for (final spot in line.spots) spot.y],
          ],
          [
            [70.4, 70.4],
            [60, 60],
            [80, 80],
          ],
        );
        final band = data.betweenBarsData.single;
        expect((band.fromIndex, band.toIndex), (1, 2));
        expect(find.text(english.gapsTitle), findsNothing);
        expect(
          find.text(english.chartDayTick(DateTime(2026, 12, 22, 18))),
          findsOneWidget,
        );

        // Touching the line shows that minute's numbers.
        final spot = LineBarSpot(
          data.lineBarsData.first,
          0,
          data.lineBarsData.first.spots.first,
        );
        final tooltips = data.lineTouchData.touchTooltipData.getTooltipItems([
          spot,
        ]);
        expect(
          tooltips.single?.text,
          english.chartMinute(70, 60, 80, ago(const Duration(minutes: 600))),
        );
      });
    });

    testWidgets('while touched, shows the nearest reading only', (
      tester,
    ) async {
      await inClock(() async {
        addReading(const Duration(minutes: 32), 90);
        addReading(const Duration(minutes: 31, seconds: 30), 100);
        addReading(const Duration(minutes: 31), 120);
        await pumpScreen(tester);
        expect(chart(tester).showingTooltipIndicators, isEmpty);

        // Just right of the last of three lone readings, all near it.
        final box = tester.getRect(find.byType(LineChart));
        final place = chart(tester).lineBarsData.last.spots.first.x;
        final gesture = await tester.startGesture(
          Offset(
            box.left + 40 + place / chart(tester).maxX * (box.width - 40) + 1,
            box.center.dy,
          ),
        );
        await tester.pump(const Duration(milliseconds: 600));

        final data = chart(tester);
        final shown = data.showingTooltipIndicators.single.showingSpots;
        expect(
          [
            for (final item
                in data.lineTouchData.touchTooltipData.getTooltipItems(shown))
              item?.text,
          ],
          [english.chartReading(120, ago(const Duration(minutes: 31)))],
        );
        expect(
          [for (final line in data.lineBarsData) line.showingIndicators],
          [
            <int>[],
            <int>[],
            [0],
          ],
        );

        await gesture.up();
        await tester.pump();
        expect(chart(tester).showingTooltipIndicators, isEmpty);
      });
    });

    testWidgets('marks each midnight of a week', (tester) async {
      await inClock(() async {
        store.minutes.add(
          HeartRateSpan(
            firstAt: ago(const Duration(days: 3)).toUtc(),
            lastAt: ago(const Duration(days: 3)).toUtc(),
            lowest: beatsPerMinuteOf(60),
            average: averageHeartRateOf(60),
            highest: beatsPerMinuteOf(60),
          ),
        );
        await pumpScreen(tester);
        await tester.tap(find.text(english.weekRange));
        await tester.pump();
        await tester.pump();

        expect(chart(tester).extraLinesData.verticalLines, hasLength(7));
        expect(
          find.text(english.chartWeekTick(DateTime(2026, 12, 20))),
          findsOneWidget,
        );
        expect(
          find.text(english.weekShown(ago(const Duration(days: 7)), _now)),
          findsOneWidget,
        );
      });
    });

    testWidgets('goes back and forward in time', (tester) async {
      await inClock(() async {
        addReading(const Duration(minutes: 90), 72);
        await pumpScreen(tester);
        expect(find.text(english.noReadingsTitle), findsOneWidget);
        IconButton later() =>
            tester.widget(find.widgetWithIcon(IconButton, Icons.chevron_right));
        expect(later().onPressed, isNull);

        await tester.tap(find.byTooltip(english.earlierTooltip));
        await tester.pump();
        await tester.pump();
        expect(find.byType(HeartRateChart), findsOneWidget);
        final from = ago(const Duration(hours: 2));
        expect(
          find.text(
            english.hourShown(from, from, ago(const Duration(hours: 1))),
          ),
          findsOneWidget,
        );

        await tester.tap(find.byTooltip(english.laterTooltip));
        await tester.pump();
        await tester.pump();
        expect(find.text(english.noReadingsTitle), findsOneWidget);
        expect(later().onPressed, isNull);
      });
    });

    testWidgets('has no demo label unless given one, as in release '
        'builds', (tester) async {
      await inClock(() async {
        await pumpScreen(tester);
        expect(tester.widget<AppBar>(find.byType(AppBar)).actions, isEmpty);
      });
    });

    testWidgets("says so when the store can't be read, never that there's "
        'nothing, and tries again', (tester) async {
      await inClock(() async {
        addReadingsWithGap();
        store.failsQueries = true;
        await pumpScreen(tester);
        expect(find.text(english.historyFailedTitle), findsOneWidget);
        expect(find.text(english.noReadingsTitle), findsNothing);

        store.failsQueries = false;
        await tester.tap(find.text(english.tryAgain));
        await tester.pump();
        await tester.pump();
        expect(find.byType(HeartRateChart), findsOneWidget);
      });
    });

    for (final (what, size) in [
      ('small', const Size(320, 568)),
      ('sideways', const Size(568, 320)),
    ]) {
      testWidgets('fits a $what screen with large text', (tester) async {
        tester.view
          ..physicalSize = size
          ..devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await inClock(() async {
          addReadingsWithGap();
          // An overflow fails the test.
          await pumpScreen(tester);
          expect(find.text(english.historyTitle), findsOneWidget);

          store.failsQueries = true;
          await tester.tap(find.byTooltip(english.earlierTooltip));
          await tester.pump();
          await tester.pump();
          expect(
            find.text(english.historyFailedTitle, skipOffstage: false),
            findsOneWidget,
          );
        });
      });
    }
  });
}
