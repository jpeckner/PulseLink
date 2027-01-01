// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'dart:async';

import 'package:pulselink/data/reading_recorder.dart';
import 'package:pulselink/data/strap_data_source.dart';
import 'package:pulselink/domain/battery_level.dart';
import 'package:pulselink/domain/heart_rate_sample.dart';
import 'package:pulselink/domain/stored_reading.dart';
import 'package:pulselink/domain/strap_connection_failure.dart';

/// A [StrapDataSource] that passes on whichever source is current: none at
/// launch, then a strap once one is picked (or, in debug and profile builds,
/// demo data). Everything above it keeps the same source for the app's life,
/// including the debug override in debug builds, which therefore works on
/// real strap data too.
///
/// It owns the current source, and disposes it when switching away or when
/// it's disposed itself.
///
/// It's where readings enter the store: it hands every sample from the
/// current source to `recorder`, along with when samples are lost or stop,
/// including on a switch. The app shows only what's stored.
///
/// `wrap`, if given, wraps each source as it becomes current, before its
/// samples are stored: in debug builds, the debug override, so what it
/// fakes is stored and shown like real data.
class SwitchableStrapDataSource implements StrapDataSource {
  /// Starts with [initial], wrapped, as the current source.
  new(StrapDataSource initial, {required this._recorder, this._wrap}) {
    _forward(_wrapped(initial));
  }

  /// Starts with no source: [start] reports [StrapDataSourceNoStrap] until
  /// [switchTo] gives it one.
  new empty({required this._recorder, this._wrap});

  final ReadingRecorder _recorder;
  final StrapDataSource Function(StrapDataSource source)? _wrap;

  /// The source passed on, wrapped; null until one is switched to.
  StrapDataSource? _current;
  final _samples = StreamController<HeartRateSample>.broadcast();
  final _connectionLost = StreamController<StrapConnectionFailure>.broadcast();
  final _batteryLevel = StreamController<BatteryLevel?>.broadcast();
  StreamSubscription<HeartRateSample>? _forwarding;
  StreamSubscription<StrapConnectionFailure>? _forwardingLost;
  StreamSubscription<BatteryLevel?>? _forwardingBattery;
  bool _isDisposed = false;

  /// Samples from the current source only. A broadcast stream that stays
  /// open across switches, and closes on [dispose].
  @override
  Stream<HeartRateSample> get samples => _samples.stream;

  /// Lost connections from the current source only. Stays open across
  /// switches, and closes on [dispose].
  @override
  Stream<StrapConnectionFailure> get connectionLost => _connectionLost.stream;

  /// The current source's battery level. Null when [switchTo] switches, since
  /// the new source's level isn't known yet. Stays open across switches, and
  /// closes on [dispose].
  @override
  Stream<BatteryLevel?> get batteryLevel => _batteryLevel.stream;

  /// Starts the current source. With no source, completes with
  /// [StrapDataSourceNoStrap] at once. After [dispose], completes with
  /// [StrapDataSourceStartCancelled] at once.
  @override
  Future<StrapDataSourceStartResult> start() {
    if (_isDisposed) {
      return Future.value(const .cancelled());
    }
    return _current?.start() ?? Future.value(const .noStrap());
  }

  @override
  Future<void> stop() {
    _recorder.stopReceiving(ConnectionEventKind.stopped);
    return _current?.stop() ?? Future.value();
  }

  /// Makes [next], wrapped, the current source, and disposes the previous
  /// one, which
  /// cancels a start still in progress on it. [next] isn't started: callers
  /// start it, such as with `LiveHeartRateCubit.restart()`.
  ///
  /// After [dispose], it disposes [next] instead, since this owns it.
  Future<void> switchTo(StrapDataSource next) async {
    if (_isDisposed) {
      await next.dispose();
      return;
    }
    await _replace(_wrapped(next));
  }

  /// Goes back to no source, as at launch, and disposes the current one:
  /// [start] then reports [StrapDataSourceNoStrap] until [switchTo] gives it
  /// another. Does nothing after [dispose].
  Future<void> clear() async {
    if (_isDisposed) {
      return;
    }
    await _replace(null);
  }

  /// Makes [next] current, or none if it's null, and disposes the previous
  /// source.
  Future<void> _replace(StrapDataSource? next) async {
    final previous = _current;
    _recorder.stopReceiving(ConnectionEventKind.stopped);
    // Cancelled and replaced before awaiting, so nothing from the previous
    // source is passed on, or stored, after this call.
    final cancelling = [
      ?_forwarding?.cancel(),
      ?_forwardingLost?.cancel(),
      ?_forwardingBattery?.cancel(),
    ];
    _forwarding = null;
    _forwardingLost = null;
    _forwardingBattery = null;
    _current = null;
    if (next != null) {
      _forward(next);
    }
    // The previous source's level no longer applies.
    _batteryLevel.add(null);
    try {
      // Waits for both, even if one fails.
      await Future.wait(cancelling);
    } finally {
      // Dispose even if unsubscribing failed; the error still reaches the
      // caller.
      await previous?.dispose();
    }
  }

  /// Makes [source] current, storing and passing on what it sends.
  void _forward(StrapDataSource source) {
    _current = source;
    // No onError: a source's streams never carry errors.
    _forwarding = source.samples.listen(_onSample);
    _forwardingLost = source.connectionLost.listen(_onConnectionLost);
    _forwardingBattery = source.batteryLevel.listen(_batteryLevel.add);
  }

  StrapDataSource _wrapped(StrapDataSource source) =>
      _wrap?.call(source) ?? source;

  void _onSample(HeartRateSample sample) {
    _recorder.record(sample);
    _samples.add(sample);
  }

  void _onConnectionLost(StrapConnectionFailure failure) {
    _recorder.stopReceiving(ConnectionEventKind.lost);
    _connectionLost.add(failure);
  }

  @override
  Future<void> dispose() async {
    if (_isDisposed) {
      return;
    }
    _isDisposed = true;
    _recorder.stopReceiving(ConnectionEventKind.stopped);
    try {
      final cancelling = [
        ?_forwarding?.cancel(),
        ?_forwardingLost?.cancel(),
        ?_forwardingBattery?.cancel(),
      ];
      _forwarding = null;
      _forwardingLost = null;
      _forwardingBattery = null;
      try {
        await Future.wait(cancelling);
      } finally {
        await _current?.dispose();
      }
    } finally {
      // Close even if disposing failed; the error still reaches the caller.
      await _samples.close();
      await _connectionLost.close();
      await _batteryLevel.close();
    }
  }
}
