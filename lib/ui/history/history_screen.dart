// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:material_ui/material_ui.dart';
import 'package:pulselink/l10n/l10n.dart';
import 'package:pulselink/ui/widgets/disclaimer_banner.dart';

/// The History tab. For now it only says that readings are saved and that
/// their chart is coming, so it never looks like an empty history.
class HistoryScreen extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    return Scaffold(
      // On the left, as on the Live tab, whose buttons keep iOS from
      // centering its title.
      appBar: AppBar(title: Text(l10n.historyTitle), centerTitle: false),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.show_chart,
                          size: 48,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          l10n.historyComingTitle,
                          style: theme.textTheme.titleLarge,
                          textAlign: .center,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          l10n.historyComingDetail,
                          style: theme.textTheme.bodyLarge,
                          textAlign: .center,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const DisclaimerBanner(),
            ],
          ),
        ),
      ),
    );
  }
}
