// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:pulselink/data/device_storage.dart';
import 'package:pulselink/data/reading_store.dart';

const int _megabyte = 1000 * 1000;

/// Says whether the phone is nearly out of space, so the storage banner can
/// warn before readings stop being saved.
///
/// Nearly full under [nearlyFullBelow] free, and not again until over
/// [clearsAbove], so the warning doesn't flicker as space hovers around
/// one line.
///
/// Checks when started, whenever asked (such as when the app returns to the
/// foreground), as soon as a save finds storage full, and otherwise at most
/// every [checkEvery] as readings are saved. Following saves, rather than a
/// timer, checks while space matters, and not while nothing is being saved.
/// One check runs at a time; asking during one checks again once it ends.
class LowStorageMonitor {
  /// `saves` is each save's result, such as `ReadingStore.addResults`.
  new({
    required this._storage,
    required this._saves,
    this.checkEvery = const Duration(minutes: 15),
    this.nearlyFullBelow = 500 * _megabyte,
    this.clearsAbove = 750 * _megabyte,
  });

  final DeviceStorage _storage;
  final Stream<ReadingStoreResult> _saves;

  /// The longest gap between checks while readings are being saved.
  final Duration checkEvery;

  /// The free bytes under which the phone is nearly full.
  final int nearlyFullBelow;

  /// The free bytes over which a nearly full phone has room again.
  final int clearsAbove;

  final _changes = StreamController<bool>.broadcast();
  StreamSubscription<ReadingStoreResult>? _subscription;
  bool _nearlyFull = false;
  bool _closed = false;

  /// When the last check started; null before the first.
  DateTime? _lastChecked;

  /// The check running now, if any.
  Future<void>? _checking;

  /// Whether to check again once the running check ends, since something
  /// asked during it.
  bool _checkAgain = false;

  /// Whether the phone was nearly full at the last check that could say.
  /// False until then.
  bool get isNearlyFull => _nearlyFull;

  /// Each change to [isNearlyFull].
  Stream<bool> get changes => _changes.stream;

  /// Checks now, then follows saves. Safe to call more than once; does
  /// nothing after [close].
  void start() {
    if (_closed || _subscription != null) {
      return;
    }
    check();
    // No onError: the store's results never carry errors.
    _subscription = _saves.listen(_onSave);
  }

  /// Checks now, or, if a check is running, once it ends. Does nothing
  /// after [close].
  void check() {
    if (_closed) {
      return;
    }
    if (_checking != null) {
      _checkAgain = true;
      return;
    }
    // Not awaited: whoever asks doesn't wait for the answer, which arrives
    // through [changes]. DeviceStorage never fails, so this only fails on
    // a bug, which is left for the zone's error handler; close() awaits it.
    unawaited(_checking = _checkUntilCurrent());
  }

  void _onSave(ReadingStoreResult result) {
    switch (result) {
      case ReadingStoreResult.storageFull:
        check();
      case ReadingStoreResult.done || ReadingStoreResult.failed:
        // A failure that isn't storage full says nothing about the space.
        if (_isCheckDue()) {
          check();
        }
    }
  }

  /// Whether [checkEvery] has passed since the last check, or there hasn't
  /// been one.
  bool _isCheckDue() {
    final last = _lastChecked;
    if (last == null) {
      return true;
    }
    // A clock set back counts as due, so checking can't stall until it
    // catches up.
    final now = clock.now();
    return now.isBefore(last) || now.difference(last) >= checkEvery;
  }

  Future<void> _checkUntilCurrent() async {
    try {
      do {
        _checkAgain = false;
        _lastChecked = clock.now();
        _onAvailable(await _storage.availableBytes());
      } while (_checkAgain && !_closed);
    } finally {
      _checking = null;
    }
  }

  void _onAvailable(int? bytes) {
    if (_closed || bytes == null) {
      // No answer says nothing new, so the last one stands.
      return;
    }
    final nearlyFull = switch (_nearlyFull) {
      true => bytes <= clearsAbove,
      false => bytes < nearlyFullBelow,
    };
    if (nearlyFull != _nearlyFull) {
      _nearlyFull = nearlyFull;
      _changes.add(nearlyFull);
    }
  }

  /// Stops checking, waits for a check that's running, and closes
  /// [changes].
  Future<void> close() async {
    _closed = true;
    try {
      // Together, so a failure in one doesn't leave the other unawaited.
      await Future.wait([?_subscription?.cancel(), ?_checking]);
    } finally {
      // Closed even if a step failed; the error still reaches the caller.
      await _changes.close();
    }
  }
}
