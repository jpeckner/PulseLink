// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulselink/blocs/readings_chart/readings_chart_cubit.dart';
import 'package:pulselink/blocs/readings_chart/readings_chart_state.dart';
import 'package:pulselink/data/app_settings.dart';
import 'package:pulselink/data/reading_store.dart';
import 'package:pulselink/domain/heart_rate_history.dart';
import 'package:pulselink/l10n/l10n.dart';
import 'package:pulselink/ui/history/heart_rate_chart.dart';
import 'package:pulselink/ui/widgets/disclaimer_banner.dart';
import 'package:pulselink/ui/widgets/problem_view.dart';

/// The History tab: a chart of every stored reading, an hour, a day or a
/// week at a time.
class HistoryScreen extends StatelessWidget {
  const new({
    required this.store,
    required this.appSettings,
    this.debugBadge,
    super.key,
  });

  /// Read only while this screen shows.
  final ReadingStore store;

  /// For [ProblemView]; a failure to read the store isn't fixed there.
  final AppSettings appSettings;

  /// Shown at the end of the app bar, given what the chart shows: debug and
  /// profile builds' demo label. Null in release builds.
  final Widget Function(ReadingsChartState state)? debugBadge;

  @override
  Widget build(BuildContext context) {
    // The cubit lives as long as this screen: BlocProvider closes it when
    // the screen goes away. It doesn't await close(), so a failure to
    // unsubscribe goes to the zone's error handler.
    return BlocProvider(
      create: (_) => ReadingsChartCubit(store: store),
      child: _ShowWhileVisible(
        child: _HistoryView(appSettings: appSettings, debugBadge: debugBadge),
      ),
    );
  }
}

/// Tells the cubit when this tab shows and hides: the tab bar keeps the
/// screen while another tab shows, and it shouldn't go on reading.
class _ShowWhileVisible extends StatefulWidget {
  const new({required this.child});

  final Widget child;

  @override
  State<_ShowWhileVisible> createState() => _ShowWhileVisibleState();
}

class _ShowWhileVisibleState extends State<_ShowWhileVisible> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final cubit = context.read<ReadingsChartCubit>();
    // Tickers are off in a tab that isn't showing, and this runs again when
    // that changes.
    if (TickerMode.valuesOf(context).enabled) {
      cubit.show();
    } else {
      cubit.hide();
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _HistoryView extends StatelessWidget {
  const new({required this.appSettings, required this.debugBadge});

  final AppSettings appSettings;
  final Widget Function(ReadingsChartState state)? debugBadge;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // On the left, as on the Live tab, whose buttons keep iOS from
      // centering its title.
      appBar: AppBar(
        title: Text(context.l10n.historyTitle),
        centerTitle: false,
        actions: [
          if (debugBadge case final badge?)
            BlocBuilder<ReadingsChartCubit, ReadingsChartState>(
              builder: (_, state) => badge(state),
            ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          child: Column(
            children: [
              Expanded(
                child: BlocBuilder<ReadingsChartCubit, ReadingsChartState>(
                  // Everything scrolls together, so it all fits on a small
                  // screen, sideways or with large text.
                  builder: (context, state) => CustomScrollView(
                    slivers: [
                      SliverToBoxAdapter(child: _RangeControls(state: state)),
                      ..._content(context, state),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              const DisclaimerBanner(),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _content(BuildContext context, ReadingsChartState state) =>
      switch (state.content) {
        ReadingsChartLoading() => const [
          _Centered(child: CircularProgressIndicator()),
        ],
        ReadingsChartFailed() => [
          _Centered(
            child: ProblemView(
              message: (
                icon: Icons.error_outline,
                title: context.l10n.historyFailedTitle,
                detail: context.l10n.historyFailedDetail,
                isFixedInSettings: false,
              ),
              appSettings: appSettings,
              onTryAgain: context.read<ReadingsChartCubit>().tryAgain,
            ),
          ),
        ],
        ReadingsChartLoaded(:final history) when history.runs.isEmpty => const [
          _Centered(child: _NoReadings()),
        ],
        ReadingsChartLoaded(:final history) => [
          SliverToBoxAdapter(
            child: SizedBox(
              height: 280,
              child: HeartRateChart(
                history: history,
                range: state.range,
                from: state.from,
                to: state.to,
              ),
            ),
          ),
          if (history.gaps.isNotEmpty) _GapList(state.range, history.gaps),
        ],
      };
}

/// Fills what's left of the screen, scrolling if that's too little.
class _Centered extends StatelessWidget {
  const new({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => SliverFillRemaining(
    hasScrollBody: false,
    child: Padding(
      padding: const EdgeInsets.all(8),
      child: Center(child: child),
    ),
  );
}

/// How much time to show, and buttons to go back and forward by that much.
class _RangeControls extends StatelessWidget {
  const new({required this.state});

  final ReadingsChartState state;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<ReadingsChartCubit>();
    final from = state.from.toLocal();
    final to = state.to.toLocal();
    return Column(
      children: [
        SegmentedButton<ChartRange>(
          segments: [
            for (final range in ChartRange.values)
              ButtonSegment(
                value: range,
                label: Text(switch (range) {
                  ChartRange.hour => l10n.hourRange,
                  ChartRange.day => l10n.dayRange,
                  ChartRange.week => l10n.weekRange,
                }),
              ),
          ],
          selected: {state.range},
          showSelectedIcon: false,
          // Always one: neither none nor several can be selected.
          onSelectionChanged: (selected) => selected.forEach(cubit.selectRange),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            IconButton(
              icon: const Icon(Icons.chevron_left),
              tooltip: l10n.earlierTooltip,
              onPressed: state.canShowEarlier ? cubit.showEarlier : null,
            ),
            Expanded(
              child: Text(switch (state.range) {
                ChartRange.hour => l10n.hourShown(from, from, to),
                ChartRange.day => l10n.dayShown(from, to),
                ChartRange.week => l10n.weekShown(from, to),
              }, textAlign: .center),
            ),
            IconButton(
              icon: const Icon(Icons.chevron_right),
              tooltip: l10n.laterTooltip,
              onPressed: state.isLatest ? null : cubit.showLater,
            ),
          ],
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

class _NoReadings extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.show_chart, size: 48, color: theme.colorScheme.primary),
        const SizedBox(height: 16),
        Text(
          l10n.noReadingsTitle,
          style: theme.textTheme.titleLarge,
          textAlign: .center,
        ),
        const SizedBox(height: 8),
        Text(
          l10n.noReadingsDetail,
          style: theme.textTheme.bodyLarge,
          textAlign: .center,
        ),
      ],
    );
  }
}

/// When each gap was, and why, newest first.
class _GapList extends StatelessWidget {
  const new(this.range, this.gaps);

  final ChartRange range;
  final List<HeartRateGap> gaps;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final newestFirst = gaps.reversed.toList();
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Semantics(
              header: true,
              child: Text(
                l10n.gapsTitle,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          ),
        ),
        SliverList.builder(
          itemCount: newestFirst.length,
          itemBuilder: (context, index) {
            final gap = newestFirst[index];
            final start = gap.start.toLocal();
            final end = gap.end.toLocal();
            return ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: Icon(switch (gap.reason) {
                HeartRateGapReason.connectionLost => Icons.link_off,
                HeartRateGapReason.stopped => Icons.swap_horiz,
                HeartRateGapReason.unknown => Icons.heart_broken_outlined,
              }),
              title: Text(switch (gap.reason) {
                HeartRateGapReason.connectionLost => l10n.gapConnectionLost,
                HeartRateGapReason.stopped => l10n.gapStopped,
                HeartRateGapReason.unknown => l10n.gapUnknown,
              }),
              subtitle: Text(switch (range) {
                ChartRange.hour when DateUtils.isSameDay(start, end) =>
                  l10n.gapTimes(start, end),
                ChartRange.hour ||
                ChartRange.day ||
                ChartRange.week => l10n.gapTimesWithDate(start, end),
              }),
            );
          },
        ),
      ],
    );
  }
}
