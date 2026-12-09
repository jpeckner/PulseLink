// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:pulselink/data/tracker_service.dart';
import 'package:pulselink/domain/app_version.dart';

/// Reads the installed app's version and build number from the platform,
/// through the `package_info_plus` plugin.
class PlatformAppVersionSource {
  /// [loadPackageInfo] stands in for the plugin in tests. A failure on the
  /// platform channel is reported to `tracker`.
  new({required this._tracker, Future<PackageInfo> Function()? loadPackageInfo})
    : _loadPackageInfo = loadPackageInfo ?? PackageInfo.fromPlatform;

  final TrackerService _tracker;
  final Future<PackageInfo> Function() _loadPackageInfo;

  /// The app's version, or null if the platform can't say. A failure on the
  /// platform channel completes with null rather than failing: the version
  /// is only shown, so the app carries on without it. Errors (bugs) still
  /// fail the future.
  Future<AppVersion?> read() async {
    final PackageInfo info;
    try {
      info = await _loadPackageInfo();
    } on PlatformException catch (error, stackTrace) {
      // The plugin only reads the app's own bundle or package, so this means
      // the channel itself failed.
      _report(error, stackTrace);
      return null;
    } on MissingPluginException catch (error, stackTrace) {
      // The plugin isn't registered: a build problem, not something the
      // user did.
      _report(error, stackTrace);
      return null;
    }

    final version = AppVersion.tryFrom(
      name: info.version,
      buildNumber: info.buildNumber,
    );
    if (version == null) {
      _tracker.logInfo(
        'The platform reported a blank version or build number',
        name: 'version',
      );
    }

    return version;
  }

  void _report(Object error, StackTrace stackTrace) {
    _tracker.logError(
      'Reading the app version failed on the platform channel',
      name: 'version',
      error: error,
      stackTrace: stackTrace,
    );
  }
}
