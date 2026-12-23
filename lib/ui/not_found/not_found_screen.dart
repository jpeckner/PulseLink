// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:material_ui/material_ui.dart';
import 'package:pulselink/l10n/l10n.dart';

/// Shown for a path the app has no screen for, such as a bad link.
class NotFoundScreen extends StatelessWidget {
  const new({required this.onGoToLive, super.key});

  /// Opens the live heart rate, since there's nothing to go back to.
  final VoidCallback onGoToLive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.appTitle)),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  l10n.notFoundTitle,
                  style: theme.textTheme.titleLarge,
                  textAlign: .center,
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.notFoundDetail,
                  style: theme.textTheme.bodyLarge,
                  textAlign: .center,
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: onGoToLive,
                  child: Text(l10n.goToLiveButton),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
