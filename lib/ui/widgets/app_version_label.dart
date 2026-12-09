// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:material_ui/material_ui.dart';
import 'package:pulselink/domain/app_version.dart';
import 'package:pulselink/l10n/l10n.dart';

/// The app's version and build number, such as "App Version: 1.0.0 (2)",
/// in small text at the bottom of the live screen.
class AppVersionLabel extends StatelessWidget {
  const new({required this.version, super.key});

  final AppVersion version;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    return Text(
      l10n.appVersion(version.name, version.buildNumber),
      semanticsLabel: l10n.appVersionLabel(version.name, version.buildNumber),
      textAlign: TextAlign.center,
      style: theme.textTheme.labelSmall?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}
