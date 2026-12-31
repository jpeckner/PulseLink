// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:pulselink/app/routes.dart';
import 'package:pulselink/blocs/live_heart_rate/live_heart_rate_cubit.dart';
import 'package:pulselink/blocs/readings_chart/readings_chart_state.dart';
import 'package:pulselink/blocs/storage_warning/storage_warning_cubit.dart';
import 'package:pulselink/blocs/strap_battery/strap_battery_cubit.dart';
import 'package:pulselink/data/app_settings.dart';
import 'package:pulselink/data/reading_store.dart';
import 'package:pulselink/data/strap_scanner.dart';
import 'package:pulselink/domain/app_version.dart';
import 'package:pulselink/domain/discovered_strap.dart';
import 'package:pulselink/ui/history/history_screen.dart';
import 'package:pulselink/ui/home/home_tabs_screen.dart';
import 'package:pulselink/ui/live/live_heart_rate_screen.dart';
import 'package:pulselink/ui/live/storage_warning_banner.dart';
import 'package:pulselink/ui/picker/strap_picker_screen.dart';

/// The app's screens, at the paths in routes.dart: the tabs in [HomeTab], and
/// what opens over them. Passes each screen its dependencies through its
/// constructor, so a missing one is a compile error, and what it opens as
/// callbacks, so screens never use the router themselves.
///
/// Create it once, not while building a widget: it holds which screens are
/// open. The caller owns everything passed in, and the router.
///
/// [appSettings] is opened from the screens when Bluetooth permission is
/// denied, and [onStrapSelected] is called with the strap picked in the
/// strap picker. [appVersion] is null if the platform couldn't say.
///
/// [debugControls], [debugBadge] and [onTitleLongPress] are debug tooling
/// for the live screen, and [historyDebugBadge] for the History tab, given
/// what its chart shows. They're only supplied in non-release builds.
GoRouter pulseLinkRouter({
  required LiveHeartRateCubit liveHeartRateCubit,
  required StrapBatteryCubit strapBatteryCubit,
  required StorageWarningCubit storageWarningCubit,
  required StrapScanner strapScanner,
  required ReadingStore readingStore,
  required AppSettings appSettings,
  required ValueChanged<DiscoveredStrap> onStrapSelected,
  required AppVersion? appVersion,
  Widget? debugControls,
  Widget? debugBadge,
  VoidCallback? onTitleLongPress,
  Widget Function(ReadingsChartState state)? historyDebugBadge,
}) {
  // The navigator above the tabs.
  final rootNavigatorKey = GlobalKey<NavigatorState>();

  List<RouteBase> routesFor(HomeTab tab) => switch (tab) {
    HomeTab.live => [
      GoRoute(
        path: LiveRoute.path,
        builder: (_, _) => LiveHeartRateScreen(
          cubit: liveHeartRateCubit,
          batteryCubit: strapBatteryCubit,
          appSettings: appSettings,
          openStrapPicker: (context) =>
              const StrapPickerRoute().push<DiscoveredStrap>(context),
          onStrapSelected: onStrapSelected,
          appVersion: appVersion,
          storageWarning: StorageWarningBanner(cubit: storageWarningCubit),
          debugControls: debugControls,
          debugBadge: debugBadge,
          onTitleLongPress: onTitleLongPress,
        ),
        routes: [
          GoRoute(
            path: StrapPickerRoute.path,
            // Over the tab bar: inside the tab, it would go on scanning
            // while another tab shows.
            parentNavigatorKey: rootNavigatorKey,
            builder: (_, _) => StrapPickerScreen(
              scanner: strapScanner,
              appSettings: appSettings,
            ),
          ),
        ],
      ),
    ],
    HomeTab.history => [
      GoRoute(
        path: HistoryRoute.path,
        builder: (_, _) => HistoryScreen(
          store: readingStore,
          appSettings: appSettings,
          debugBadge: historyDebugBadge,
        ),
      ),
    ],
  };

  return GoRouter(
    navigatorKey: rootNavigatorKey,
    routes: [
      // Keeps each tab's screens, and their state, while another tab shows.
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => HomeTabsScreen(
          selectedIndex: shell.currentIndex,
          // Tapping the showing tab goes back to its first screen.
          onTabSelected: (index) => shell.goBranch(
            index,
            initialLocation: index == shell.currentIndex,
          ),
          child: shell,
        ),
        // In the tab bar's order, so their indexes match.
        branches: [
          for (final tab in HomeTab.values)
            StatefulShellBranch(routes: routesFor(tab)),
        ],
      ),
    ],
    // An unknown path is outside input, such as a bad link, not an error. It
    // only opens the app: what's showing stays, or at launch, when nothing is
    // yet, the live screen opens.
    onException: (_, _, router) {
      if (router.routerDelegate.currentConfiguration.isEmpty) {
        router.go(const LiveRoute().location);
      }
    },
  );
}
