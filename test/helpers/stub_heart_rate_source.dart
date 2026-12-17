// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pulselink/domain/debug/heart_rate_source.dart';

/// Where the heart rate comes from, set by hand, for the debug widgets that
/// show it.
class StubHeartRateSource extends Cubit<HeartRateSource> {
  new([super.initialState = HeartRateSource.strap]);

  void show(HeartRateSource source) => emit(source);
}
