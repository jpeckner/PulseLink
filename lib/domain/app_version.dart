// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:meta/meta.dart';

/// The installed app's version name and build number, such as 1.0.0 and 2,
/// as the platform reports them (iOS's `CFBundleShortVersionString` and
/// `CFBundleVersion`, Android's `versionName` and `versionCode`). Both come
/// from `version:` in pubspec.yaml.
///
/// The only way to get one is [tryFrom], which trims both and returns null
/// if either is blank, so the app never shows half a version.
@immutable
final class AppVersion {
  const new _({required this.name, required this.buildNumber});

  /// [name] and [buildNumber] without surrounding whitespace, or null if
  /// either is blank.
  static AppVersion? tryFrom({
    required String name,
    required String buildNumber,
  }) {
    final trimmedName = name.trim();
    final trimmedBuildNumber = buildNumber.trim();
    if (trimmedName.isEmpty || trimmedBuildNumber.isEmpty) {
      return null;
    }

    return AppVersion._(name: trimmedName, buildNumber: trimmedBuildNumber);
  }

  /// The version users see, such as 1.0.0.
  final String name;

  /// The build number, such as 2, which goes up with every build released.
  final String buildNumber;

  @override
  bool operator ==(Object other) =>
      other is AppVersion &&
      other.name == name &&
      other.buildNumber == buildNumber;

  @override
  int get hashCode => Object.hash(name, buildNumber);

  @override
  String toString() => '$name+$buildNumber';
}
