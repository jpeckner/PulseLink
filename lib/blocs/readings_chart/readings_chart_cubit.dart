// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:clock/clock.dart';
import 'package:pulselink/blocs/readings_chart/readings_chart_state.dart';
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
  List<ConnectionEvent> _events = const [];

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
        if (_isShowing && state.isLatest && !_isLoading && _isRefreshDue()) {
          _refresh();
        }
      case ReadingStoreResult.storageFull || ReadingStoreResult.failed:
        // Nothing new to show.
        break;
    }
  }

  /// Whether new readings would move the chart enough to see. Under a
  /// 7,200th of its width is less than a pixel, so a week isn't redrawn
  /// every second.
  bool _isRefreshDue() {
    final loadedAt = _loadedAt;
    if (loadedAt == null) {
      return true;
    }
    // A clock set back counts as due, so refreshing can't stall until it
    // catches up.
    final now = clock.now();
    return now.isBefore(loadedAt) ||
        now.difference(loadedAt) >= state.range.length ~/ 7200;
  }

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

  /// Reads from [since], or everything the chart shows if that's null or
  /// before the chart starts.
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
    final spans = await _readSpans(window.range, from, window.to);
    final events = await _store.connectionEventsBetween(
      from: from,
      to: window.to,
    );
    if (isClosed || load != _lastLoad) {
      return;
    }
    _loadedAt = clock.now();
    switch ((spans, events)) {
      case (
        ReadingStoreLoaded(items: final newSpans),
        ReadingStoreLoaded(items: final newEvents),
      ):
        _spans = [
          for (final span in _spans)
            if (span.firstAt.isBefore(from) &&
                !span.lastAt.isBefore(window.from))
              span,
          ...newSpans,
        ];
        _events = [
          for (final event in _events)
            if (event.occurredAt.isBefore(from) &&
                !event.occurredAt.isBefore(window.from))
              event,
          ...newEvents,
        ];
        final history = HeartRateHistory.between(
          spans: _spans,
          events: _events,
        );
        emit(window.copyWith(content: .loaded(history)));
      case (ReadingStoreQueryFailed(), ReadingStoreLoaded()) ||
          (ReadingStoreQueryFailed(), ReadingStoreQueryFailed()) ||
          (ReadingStoreLoaded(), ReadingStoreQueryFailed()):
        emit(window.copyWith(content: const .failed()));
    }
  }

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
