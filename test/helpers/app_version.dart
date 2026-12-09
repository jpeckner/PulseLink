// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:flutter_test/flutter_test.dart';
import 'package:pulselink/domain/app_version.dart';

/// An [AppVersion] for test fixtures. Fails the test, rather than returning
/// null, if either part is blank.
AppVersion appVersionOf(String name, String buildNumber) =>
    AppVersion.tryFrom(name: name, buildNumber: buildNumber) ??
    fail('"$name" ($buildNumber) is not a valid version');
