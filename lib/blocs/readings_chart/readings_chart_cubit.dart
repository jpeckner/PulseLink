// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:clock/clock.dart';
import 'package:pulselink/blocs/readings_chart/readings_chart_state.dart';
import 'package:pulselink/data/is_due.dart';
import 'package:pulselink/data/reading_retention.dart';
import 'package:pulselink/data/reading_store.dart';
import 'package:pulselink/domain/heart_rate_history.dart';
import 'package:pulselink/domain/heart_rate_sample.dart';
import 'package:pulselink/domain/stored_reading.dart';

/// Reads the heart rate from the store for the chart, a [ChartRange] at a
/// time, and, while the chart shows the latest, adds what's stored since.
///
/// It only reads between [show] and [hide], and reads afresh at each
/// [show].
class ReadingsChartCubit extends Cubit<ReadingsChartState> {
  new({required this._store})
    : super(_loadingState(range: ChartRange.hour, end: null));

  final ReadingStore _store;
  StreamSubscription<ReadingStoreResult>? _subscription;
  bool _isShowing = false;

  /// The time the chart ends at, or null for now.
  DateTime? _end;

  /// What the chart shows, before it's split at the gaps, for adding what's
  /// new to.
  List<HeartRateSpan> _spans = const [];

  /// Numbers each load, so one that finishes after a later one started is
  /// dropped.
  int _lastLoad = 0;
  bool _isLoading = false;

  /// When what the chart shows was read.
  DateTime? _loadedAt;

  /// The chart came on screen: reads what it shows, then follows the store.
  /// What it showed before stays until that arrives. Does nothing if it's
  /// already showing, or after [close].
  void show() {
    if (isClosed || _isShowing) {
      return;
    }
    _isShowing = true;
    // No onError: the store's results never carry errors.
    _subscription ??= _store.addResults.listen(_onStored);
    _load();
  }

  /// The chart went off screen: stops reading, until [show].
  void hide() => _isShowing = false;

  /// Shows [range], ending when the chart does now.
  void selectRange(ChartRange range) => _loadWindow(range, _end);

  /// Shows the stretch before this one, unless it's too old to be kept.
  void showEarlier() {
    if (state.canShowEarlier) {
      _loadWindow(state.range, state.from);
    }
  }

  /// Shows the stretch after this one, or the latest, if that reaches now or
  /// nearly does. Time passes while looking back, so without some leeway,
  /// going back and then forward would stop just short of now, and not
  /// follow new readings.
  void showLater() {
    if (state.isLatest) {
      return;
    }
    final length = state.range.length;
    final end = state.to.add(length);
    final isNearlyNow = clock.now().difference(end) < length ~/ 20;
    _loadWindow(state.range, isNearlyNow ? null : end);
  }

  /// Reads the same stretch again, after a failure.
  void tryAgain() => _loadWindow(state.range, _end);

  void _loadWindow(ChartRange range, DateTime? end) {
    if (isClosed) {
      return;
    }
    _end = end;
    emit(_loadingState(range: range, end: end));
    _load();
  }

  void _onStored(ReadingStoreResult result) {
    switch (result) {
      case ReadingStoreResult.done:
        if (_isShowing &&
            state.isLatest &&
            !_isLoading &&
            isDue(last: _loadedAt, every: _refreshEvery)) {
          _refresh();
        }
      case ReadingStoreResult.storageFull || ReadingStoreResult.failed:
        // Nothing new to show.
        break;
    }
  }

  /// How long it takes new readings to move the chart enough to see. Under
  /// a 7,200th of its width is less than a pixel, so a week isn't redrawn
  /// every second.
  Duration get _refreshEvery => state.range.length ~/ 7200;

  /// Adds what's new to what the chart shows, or reads everything again if
  /// it couldn't be read before.
  void _refresh() {
    switch (state.content) {
      case ReadingsChartLoaded():
        // From the last span on, not after it: a minute may have more
        // readings by now.
        _load(since: _spans.lastOrNull?.firstAt);
      case ReadingsChartLoading() || ReadingsChartFailed():
        _load();
    }
  }

  /// Reads the heart rate from [since], or all the chart shows if that's
  /// null or before the chart starts.
  void _load({DateTime? since}) {
    final load = ++_lastLoad;
    _isLoading = true;
    // Not awaited: it reports how it went through the state. A store only
    // throws on a bug; that's left uncaught for the zone's error handler to
    // report.
    unawaited(
      _read(load, since).whenComplete(() {
        if (load == _lastLoad) {
          _isLoading = false;
        }
      }),
    );
  }

  Future<void> _read(int load, DateTime? since) async {
    final window = _loadingState(range: state.range, end: _end);
    final from = since != null && since.isAfter(window.from)
        ? since
        : window.from;
    final newSpans = _items(await _readSpans(window.range, from, window.to));
    final before = _items(await _store.lastHeartRateBefore(window.from));
    final after = _items(await _store.firstHeartRateFrom(window.to));
    // What ended the readings in a gap that crosses an edge can be past it.
    final events = before == null || after == null
        ? null
        : _items(
            await _store.connectionEventsBetween(
              from: before.firstOrNull ?? window.from,
              to: after.firstOrNull ?? window.to,
            ),
          );
    if (isClosed || load != _lastLoad) {
      return;
    }
    _loadedAt = clock.now();
    if (newSpans == null || before == null || after == null || events == null) {
      emit(window.copyWith(content: const .failed()));
      return;
    }
    _spans = [
      ..._spans.where((span) {
        return span.firstAt.isBefore(from) &&
            !span.lastAt.isBefore(window.from);
      }),
      ...newSpans,
    ];
    final history = HeartRateHistory.between(
      before: before.firstOrNull,
      spans: _spans,
      after: after.firstOrNull,
      events: events,
    );
    emit(window.copyWith(content: .loaded(history)));
  }

  /// What [query] found, or null if it failed.
  static List<T>? _items<T>(ReadingStoreQuery<T> query) => switch (query) {
    ReadingStoreLoaded(:final items) => items,
    ReadingStoreQueryFailed() => null,
  };

  /// Every reading for an hour, up to 3,600; a longer range by the minute.
  Future<ReadingStoreQuery<HeartRateSpan>> _readSpans(
    ChartRange range,
    DateTime from,
    DateTime to,
  ) async => switch (range) {
    ChartRange.hour => switch (await _store.readingsBetween(
      from: from,
      to: to,
    )) {
      ReadingStoreLoaded(:final items) => .loaded([
        for (final reading in items) ?_spanOf(reading),
      ]),
      ReadingStoreQueryFailed() => const .failed(),
    },
    ChartRange.day ||
    ChartRange.week => await _store.heartRateByMinute(from: from, to: to),
  };

  /// [reading]'s heart rate, or null if it has none.
  static HeartRateSpan? _spanOf(StoredReading reading) =>
      switch (reading.sample) {
        final MeasuredHeartRateSample sample => HeartRateSpan.reading(sample),
        UnavailableHeartRateSample() => null,
      };

  /// [range] up to [end], or now if that's null, with nothing read yet.
  static ReadingsChartState _loadingState({
    required ChartRange range,
    required DateTime? end,
  }) {
    final now = clock.now();
    final to = end ?? now;
    final from = to.subtract(range.length);
    return ReadingsChartState(
      range: range,
      from: from,
      to: to,
      isLatest: end == null,
      canShowEarlier: from.isAfter(now.subtract(ReadingRetention.keepFor)),
      content: const .loading(),
    );
  }

  @override
  Future<void> close() async {
    try {
      await _subscription?.cancel();
    } finally {
      // Close even if unsubscribing failed; the error still reaches the
      // caller.
      await super.close();
    }
  }
}
