// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulselink/blocs/readings_chart/readings_chart_state.dart';
import 'package:pulselink/domain/heart_rate_history.dart';
import 'package:pulselink/l10n/l10n.dart';

/// The heart rate over time: a line for each stretch of readings, with
/// nothing drawn across a gap but shading. For ranges drawn by the minute,
/// the line is each minute's average, with a band from its lowest to its
/// highest. While touched, it shows the nearest point's numbers.
class HeartRateChart extends StatefulWidget {
  const new({
    required this.history,
    required this.range,
    required this.from,
    required this.to,
    super.key,
  });

  final HeartRateHistory history;
  final ChartRange range;

  /// The times at the left and right edges.
  final DateTime from;
  final DateTime to;

  @override
  State<HeartRateChart> createState() => _HeartRateChartState();
}

class _HeartRateChartState extends State<HeartRateChart> {
  /// Space for the heart rates on the left.
  static const double _leftAxisWidth = 40;

  /// Which of the lines, and which of its points, is touched, if any.
  ({int line, int point})? _touched;

  HeartRateHistory get history => widget.history;
  ChartRange get range => widget.range;
  DateTime get from => widget.from;
  DateTime get to => widget.to;

  /// Follows a finger on the chart. Of the points near it, one per line at
  /// most, only the nearest counts: a stretch with many gaps has many lines
  /// side by side, too many to show at once.
  void _onTouch(FlTouchEvent event, LineTouchResponse? response) {
    TouchLineBarSpot? nearest;
    if (event.isInterestedForInteractions) {
      for (final spot in response?.lineBarSpots ?? <TouchLineBarSpot>[]) {
        if (nearest == null || spot.distance < nearest.distance) {
          nearest = spot;
        }
      }
    }
    final touched = nearest == null
        ? null
        : (line: nearest.barIndex, point: nearest.spotIndex);
    if (touched != _touched) {
      setState(() => _touched = touched);
    }
  }

  @override
  Widget build(BuildContext context) {
    final (:lowest, :highest) = _extent();
    return Semantics(
      label: context.l10n.chartLabel(lowest, highest),
      excludeSemantics: true,
      // The labels around the chart have little room to grow.
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.3,
        child: Column(
          children: [
            Expanded(child: _chart(context, lowest, highest)),
            Padding(
              padding: const EdgeInsets.only(left: _leftAxisWidth, top: 4),
              child: _TimeAxis(range: range, from: from, to: to),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chart(BuildContext context, int lowest, int highest) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    // From one labeled heart rate to another, just past the readings, so the
    // line isn't on an edge.
    final interval = _interval(highest - lowest);
    final bottom = ((lowest - 1) ~/ interval) * interval;
    final top = (highest ~/ interval + 1) * interval;
    final gridLine = FlLine(color: colors.outlineVariant, strokeWidth: 1);
    final lines = [
      for (final run in history.runs) ..._lines(run, colors.primary),
    ];
    // Null too if the line or point has gone since it was touched.
    final touchedLine = switch (_touched) {
      (:final line, point: _) => lines.elementAtOrNull(line),
      null => null,
    };
    final touchedPoint = switch (_touched) {
      (line: _, :final point) => touchedLine?.spots.elementAtOrNull(point),
      null => null,
    };
    return LineChart(
      // Redrawn as readings arrive: animating would never settle.
      duration: Duration.zero,
      LineChartData(
        minX: 0,
        maxX: _x(to),
        minY: bottom.toDouble(),
        maxY: top.toDouble(),
        // A minute at the left edge can start before it.
        clipData: const FlClipData.all(),
        lineBarsData: [
          for (final (index, line) in lines.indexed)
            line.copyWith(
              showingIndicators: [
                if (_touched case (line: final touched, :final point)
                    when touched == index && touchedPoint != null)
                  point,
              ],
            ),
        ],
        showingTooltipIndicators: [
          if ((_touched, touchedLine, touchedPoint) case (
            (:final line, point: _),
            final touchedLine?,
            final touchedPoint?,
          ))
            ShowingTooltipIndicators([
              LineBarSpot(touchedLine, line, touchedPoint),
            ]),
        ],
        betweenBarsData: _drawsBand
            ? [
                for (var line = 0; line < lines.length; line += 3)
                  BetweenBarsData(
                    fromIndex: line + 1,
                    toIndex: line + 2,
                    color: colors.primary.withValues(alpha: 0.2),
                  ),
              ]
            : const [],
        rangeAnnotations: RangeAnnotations(
          verticalRangeAnnotations: [
            for (final gap in history.gaps)
              VerticalRangeAnnotation(
                x1: _xInside(gap.start),
                x2: _xInside(gap.end),
                color: colors.onSurface.withValues(alpha: 0.06),
              ),
          ],
        ),
        extraLinesData: ExtraLinesData(
          verticalLines: [
            for (final tick in _ticks(range, from, to))
              VerticalLine(
                x: _x(tick),
                color: colors.outlineVariant,
                strokeWidth: 1,
              ),
          ],
        ),
        gridData: FlGridData(
          drawVerticalLine: false,
          horizontalInterval: interval.toDouble(),
          getDrawingHorizontalLine: (_) => gridLine,
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          bottomTitles: const AxisTitles(),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: _leftAxisWidth,
              interval: interval.toDouble(),
              getTitlesWidget: (value, _) => Text(
                value.toInt().toString(),
                style: theme.textTheme.bodySmall,
              ),
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          // _onTouch chooses what to show instead.
          handleBuiltInTouches: false,
          touchCallback: _onTouch,
          getTouchedSpotIndicator: (_, points) => [
            for (final _ in points)
              TouchedSpotIndicatorData(
                FlLine(color: colors.onSurface, strokeWidth: 1),
                FlDotData(getDotPainter: (_, _, _, _) => _dot(4)),
              ),
          ],
          touchTooltipData: LineTouchTooltipData(
            fitInsideHorizontally: true,
            fitInsideVertically: true,
            maxContentWidth: 200,
            getTooltipColor: (_) => colors.inverseSurface,
            getTooltipItems: (spots) => [
              for (final spot in spots) _tooltip(context, spot),
            ],
          ),
        ),
      ),
    );
  }

  /// Whether each point is a minute, with a band around it, rather than a
  /// reading.
  bool get _drawsBand => switch (range) {
    ChartRange.hour => false,
    ChartRange.day || ChartRange.week => true,
  };

  /// The lines for [run]: its average, then, for a band, its lowest and
  /// highest, which aren't drawn themselves.
  List<LineChartBarData> _lines(List<HeartRateSpan> run, Color color) => [
    LineChartBarData(
      spots: [for (final span in run) _spot(span, span.average.value)],
      color: color,
      // One point has no line, so it gets a dot.
      dotData: FlDotData(
        show: run.length == 1,
        getDotPainter: (_, _, _, _) => _dot(1.5),
      ),
    ),
    if (_drawsBand) ...[
      LineChartBarData(
        show: false,
        spots: [for (final span in run) _spot(span, _bpm(span.lowest.value))],
      ),
      LineChartBarData(
        show: false,
        spots: [for (final span in run) _spot(span, _bpm(span.highest.value))],
      ),
    ],
  ];

  FlDotPainter _dot(double radius) => FlDotCirclePainter(
    radius: radius,
    color: Theme.of(context).colorScheme.primary,
    strokeWidth: 0,
  );

  static double _bpm(int value) => value.toDouble();

  /// A point in the middle of [span].
  FlSpot _spot(HeartRateSpan span, double beatsPerMinute) =>
      FlSpot((_x(span.firstAt) + _x(span.lastAt)) / 2, beatsPerMinute);

  double _x(DateTime time) => time.difference(from).inMilliseconds.toDouble();

  /// As [_x], but no further than the chart's edges, which a gap can cross:
  /// clipData doesn't clip shading.
  double _xInside(DateTime time) => _x(time).clamp(0, _x(to)).toDouble();

  /// What's shown for a touched point, or null if it isn't one of the
  /// history's.
  LineTooltipItem? _tooltip(BuildContext context, LineBarSpot spot) {
    final run = history.runs.elementAtOrNull(
      _drawsBand ? spot.barIndex ~/ 3 : spot.barIndex,
    );
    final span = run?.elementAtOrNull(spot.spotIndex);
    if (span == null) {
      return null;
    }
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final average = span.average.value.round();
    final time = span.firstAt.toLocal();
    return LineTooltipItem(switch (range) {
      ChartRange.hour => l10n.chartReading(average, time),
      ChartRange.day || ChartRange.week => l10n.chartMinute(
        average,
        span.lowest.value,
        span.highest.value,
        time,
      ),
    }, TextStyle(color: theme.colorScheme.onInverseSurface));
  }

  /// The lowest and highest heart rates in [history]; both 0 if it's empty.
  ({int lowest, int highest}) _extent() {
    int? lowest;
    int? highest;
    for (final span in history.runs.expand((run) => run)) {
      final low = span.lowest.value;
      final high = span.highest.value;
      lowest = lowest == null || low < lowest ? low : lowest;
      highest = highest == null || high > highest ? high : highest;
    }
    return (lowest: lowest ?? 0, highest: highest ?? 0);
  }

  /// The heart rates between the lines across the chart, for readings that
  /// differ by [height].
  static int _interval(int height) => switch (height) {
    <= 40 => 10,
    <= 100 => 20,
    // A number has no closed set of cases.
    // ignore: pulselink_lints/no_catch_all_cases
    _ => 50,
  };
}

/// The times along the bottom of the chart, each under its line.
class _TimeAxis extends StatelessWidget {
  const new({required this.range, required this.from, required this.to});

  final ChartRange range;
  final DateTime from;
  final DateTime to;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final style = Theme.of(context).textTheme.bodySmall;
    final length = to.difference(from).inMilliseconds;
    // Each time, with how far across the chart it is, from 0 to 1. One too
    // near an edge would stick out past the chart.
    final labels = _ticks(range, from, to)
        .map((tick) {
          final place = tick.difference(from).inMilliseconds / length;
          return (tick: tick, place: place);
        })
        .where((label) {
          return label.place > 0.05 && label.place < 0.95;
        });
    return LayoutBuilder(
      builder: (context, constraints) => Stack(
        clipBehavior: Clip.none,
        children: [
          // Gives the row its height, even with no times in it, and the
          // chart's whole width.
          SizedBox(
            width: double.infinity,
            child: Text('', style: style),
          ),
          for (final (:tick, :place) in labels)
            Positioned(
              left: place * constraints.maxWidth,
              child: FractionalTranslation(
                translation: const Offset(-0.5, 0),
                child: Text(switch (range) {
                  ChartRange.hour => l10n.chartHourTick(tick),
                  ChartRange.day => l10n.chartDayTick(tick),
                  ChartRange.week => l10n.chartWeekTick(tick),
                }, style: style),
              ),
            ),
        ],
      ),
    );
  }
}

/// The local times between [from] and [to] to mark on the chart: every 15
/// minutes of an hour, every 6 hours of a day, or midnight each day of a
/// week.
///
/// Worked out as calendar times rather than by adding hours, so they stay
/// on the hour, or at midnight, when the clocks change.
List<DateTime> _ticks(ChartRange range, DateTime from, DateTime to) {
  final start = from.toLocal();
  final (:count, :tick) = switch (range) {
    ChartRange.hour => (
      count: 5,
      tick: (int step) => DateTime(
        start.year,
        start.month,
        start.day,
        start.hour,
        15 * (start.minute ~/ 15 + step),
      ),
    ),
    ChartRange.day => (
      count: 5,
      tick: (int step) => DateTime(
        start.year,
        start.month,
        start.day,
        6 * (start.hour ~/ 6 + step),
      ),
    ),
    ChartRange.week => (
      count: 8,
      tick: (int step) => DateTime(start.year, start.month, start.day + step),
    ),
  };
  return Iterable.generate(count, (index) => tick(index + 1)).where((time) {
    return time.isAfter(from) && time.isBefore(to);
  }).toList();
}
