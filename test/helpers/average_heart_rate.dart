// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:flutter_test/flutter_test.dart';
import 'package:pulselink/domain/average_heart_rate.dart';

/// An [AverageHeartRate] for test fixtures. Fails the test, rather than
/// returning null, if [value] is out of range.
AverageHeartRate averageHeartRateOf(double value) =>
    AverageHeartRate.tryFrom(value) ??
    fail('$value is not a valid average heart rate');
