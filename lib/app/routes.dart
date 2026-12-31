// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

part 'routes.g.dart';

// The app's typed routes. go_router_builder generates each one's location,
// push() and go(), so app code never writes a path, and a route's parameters
// are checked at compile time.
//
// They don't build their screens: a generated route could only find a
// screen's dependencies through its BuildContext, where a missing one fails
// at runtime. pulseLinkRouter (router.dart) builds the screens instead, from
// constructor arguments. It takes each path from here, and
// test/app/router_test.dart opens every route by its generated location, so
// the two can't come apart.

/// The Live tab: the live heart rate, where the app opens.
@TypedGoRoute<LiveRoute>(
  path: LiveRoute.path,
  routes: [TypedGoRoute<StrapPickerRoute>(path: StrapPickerRoute.path)],
)
class LiveRoute extends GoRouteData with $LiveRoute {
  const new();

  static const path = '/';
}

/// The strap picker, over the live screen and the tab bar. Push it as a
/// `DiscoveredStrap`: it returns the strap picked, or null.
class StrapPickerRoute extends GoRouteData with $StrapPickerRoute {
  const new();

  static const path = 'find-strap';
}

/// The History tab: stored readings.
@TypedGoRoute<HistoryRoute>(path: HistoryRoute.path)
class HistoryRoute extends GoRouteData with $HistoryRoute {
  const new();

  static const path = '/sessions';
}
