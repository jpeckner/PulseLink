// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:pulselink/blocs/readings_chart/readings_chart_state.dart';
import 'package:pulselink/data/drift/debug/debug_demo_readings.dart';
import 'package:pulselink/ui/debug/demo_badge.dart';

/// "Demo" in the History tab's app bar while the chart includes any demo
/// data, even if some of it is a strap's.
///
/// Debug-only, as for [DemoBadge].
class DemoHistoryBadge extends StatefulWidget {
  const new({required this.demoReadings, required this.state, super.key});

  final DemoReadings demoReadings;

  /// What the chart shows now.
  final ReadingsChartState state;

  @override
  State<DemoHistoryBadge> createState() => _DemoHistoryBadgeState();
}

class _DemoHistoryBadgeState extends State<DemoHistoryBadge> {
  bool _includesDemo = false;

  @override
  void initState() {
    super.initState();
    _check();
  }

  @override
  void didUpdateWidget(DemoHistoryBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.state, oldWidget.state)) {
      _check();
    }
  }

  /// Asks about what the chart shows now. Until that's answered, and while
  /// the chart loads, the badge stays as it was.
  void _check() {
    switch (widget.state.content) {
      case ReadingsChartLoaded():
        // Not awaited: it answers through setState, and a failure is
        // reported and answered too.
        unawaited(_ask(widget.state));
      case ReadingsChartLoading() || ReadingsChartFailed():
        break;
    }
  }

  Future<void> _ask(ReadingsChartState state) async {
    final includesDemo = await widget.demoReadings.anyBetween(
      from: state.from,
      to: state.to,
    );
    // The chart may have moved on, and asked again.
    if (mounted && identical(state, widget.state)) {
      setState(() => _includesDemo = includesDemo);
    }
  }

  @override
  Widget build(BuildContext context) => switch (widget.state.content) {
    // No chart to label.
    ReadingsChartFailed() => const SizedBox.shrink(),
    ReadingsChartLoading() || ReadingsChartLoaded() =>
      _includesDemo ? const DemoChip() : const SizedBox.shrink(),
  };
}
