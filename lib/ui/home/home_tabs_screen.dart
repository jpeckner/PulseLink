// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:material_ui/material_ui.dart';
import 'package:pulselink/l10n/l10n.dart';

/// The app's tabs, in the order the tab bar shows them.
enum HomeTab {
  /// The live heart rate.
  live,

  /// Stored readings.
  history,
}

/// The tab bar, under whichever tab is showing.
class HomeTabsScreen extends StatelessWidget {
  const new({
    required this.selectedIndex,
    required this.onTabSelected,
    required this.child,
    super.key,
  });

  /// The showing tab's index in [HomeTab.values].
  final int selectedIndex;

  /// Called with the tapped tab's index in [HomeTab.values], even if it's
  /// already showing.
  final ValueChanged<int> onTabSelected;

  /// The showing tab.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      body: child,
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: onTabSelected,
        destinations: [
          for (final tab in HomeTab.values)
            switch (tab) {
              HomeTab.live => NavigationDestination(
                icon: const Icon(Icons.monitor_heart_outlined),
                selectedIcon: const Icon(Icons.monitor_heart),
                label: l10n.liveTab,
              ),
              HomeTab.history => NavigationDestination(
                icon: const Icon(Icons.history),
                label: l10n.historyTab,
              ),
            },
        ],
      ),
    );
  }
}
