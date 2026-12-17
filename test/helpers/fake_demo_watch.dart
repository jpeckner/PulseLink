// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:pulselink/data/watch/debug/demo_watch.dart';
import 'package:pulselink/domain/debug/heart_rate_source.dart';

/// A [DemoWatch] that records each label it's asked to show.
class FakeDemoWatch implements DemoWatch {
  final shown = <HeartRateSource>[];

  @override
  Future<void> show(HeartRateSource source) async => shown.add(source);
}
