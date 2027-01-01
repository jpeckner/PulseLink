// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulselink/domain/debug/heart_rate_source.dart';

/// "Demo" in the app bar while the heart rate is demo data, and nothing for
/// a strap.
///
/// Debug-only, so release builds contain no demo label at all. Its text
/// isn't localized for the same reason.
class DemoBadge extends StatelessWidget {
  const new({required this.heartRateSource, super.key});

  /// Where the heart rate comes from now.
  final StateStreamable<HeartRateSource> heartRateSource;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<StateStreamable<HeartRateSource>, HeartRateSource>(
      bloc: heartRateSource,
      builder: (context, source) => switch (source) {
        HeartRateSource.strap => const SizedBox.shrink(),
        HeartRateSource.demo => const DemoChip(),
      },
    );
  }
}

/// The "Demo" label itself, for an app bar's actions.
class DemoChip extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(right: 16),
      child: Chip(
        label: const Text('Demo'),
        labelStyle: TextStyle(color: colors.onTertiaryContainer),
        backgroundColor: colors.tertiaryContainer,
        side: BorderSide.none,
        visualDensity: VisualDensity.compact,
      ),
    );
  }
}
