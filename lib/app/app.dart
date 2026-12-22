// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:material_ui/material_ui.dart';
import 'package:pulselink/blocs/live_heart_rate/live_heart_rate_cubit.dart';
import 'package:pulselink/blocs/storage_warning/storage_warning_cubit.dart';
import 'package:pulselink/blocs/strap_battery/strap_battery_cubit.dart';
import 'package:pulselink/data/app_settings.dart';
import 'package:pulselink/data/strap_scanner.dart';
import 'package:pulselink/domain/app_version.dart';
import 'package:pulselink/domain/discovered_strap.dart';
import 'package:pulselink/l10n/l10n.dart';
import 'package:pulselink/ui/live/live_heart_rate_screen.dart';
import 'package:pulselink/ui/live/storage_warning_banner.dart';
import 'package:pulselink/ui/picker/strap_picker_screen.dart';

/// Root widget. Owns theming and passes dependencies to screens through their
/// constructors.
class PulseLinkApp extends StatelessWidget {
  const new({
    required this.liveHeartRateCubit,
    required this.strapBatteryCubit,
    required this.storageWarningCubit,
    required this.strapScanner,
    required this.appSettings,
    required this.onStrapSelected,
    required this.appVersion,
    this.debugControls,
    this.debugBadge,
    this.onTitleLongPress,
    super.key,
  });

  /// Owned by the caller, which starts and closes it.
  final LiveHeartRateCubit liveHeartRateCubit;

  /// Owned by the caller, which closes it.
  final StrapBatteryCubit strapBatteryCubit;

  /// What the storage banner says. Owned by the caller, which starts and
  /// closes it.
  final StorageWarningCubit storageWarningCubit;

  /// Used by the strap picker, which scans only while it's open.
  final StrapScanner strapScanner;

  /// Opened from the screens when Bluetooth permission is denied.
  final AppSettings appSettings;

  /// Called with the strap picked in the strap picker.
  final ValueChanged<DiscoveredStrap> onStrapSelected;

  /// Shown at the bottom of the live screen; null if the platform couldn't
  /// say.
  final AppVersion? appVersion;

  /// Debug tooling for the live screen. Only supplied in non-release builds.
  final Widget? debugControls;

  /// Shown in the live screen's app bar, such as the demo badge. Only
  /// supplied in non-release builds.
  final Widget? debugBadge;
  final VoidCallback? onTitleLongPress;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      onGenerateTitle: (context) => context.l10n.appTitle,
      localizationsDelegates: pulseLinkLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      home: LiveHeartRateScreen(
        cubit: liveHeartRateCubit,
        batteryCubit: strapBatteryCubit,
        appSettings: appSettings,
        buildStrapPicker: (_) =>
            StrapPickerScreen(scanner: strapScanner, appSettings: appSettings),
        onStrapSelected: onStrapSelected,
        appVersion: appVersion,
        storageWarning: StorageWarningBanner(cubit: storageWarningCubit),
        debugControls: debugControls,
        debugBadge: debugBadge,
        onTitleLongPress: onTitleLongPress,
      ),
    );
  }

  static ThemeData _theme(Brightness brightness) => ThemeData(
    colorScheme: ColorScheme.fromSeed(
      seedColor: Colors.red,
      brightness: brightness,
    ),
  );
}
