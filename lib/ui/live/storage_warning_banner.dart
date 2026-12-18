// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulselink/blocs/storage_warning/storage_warning_cubit.dart';
import 'package:pulselink/blocs/storage_warning/storage_warning_state.dart';
import 'package:pulselink/data/reading_recorder.dart';
import 'package:pulselink/domain/stored_reading.dart';
import 'package:pulselink/l10n/l10n.dart';

/// The storage warning, as a banner that takes no space when there's none.
/// It sits above the heart rate rather than in its place, so the app keeps
/// working while it shows.
class StorageWarningBanner extends StatelessWidget {
  const new({required this.cubit, super.key});

  final StorageWarningCubit cubit;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<StorageWarningCubit, StorageWarningState>(
      bloc: cubit,
      builder: (context, state) => switch (state) {
        StorageWarningNone() => const SizedBox.shrink(),
        StorageWarningNearlyFull() => _NearlyFullBanner(
          onDismiss: cubit.dismiss,
        ),
        StorageWarningNotSaving(:final problem, :final since, :final limit) =>
          _NotSavingBanner(
            problem: problem,
            since: since,
            limit: limit,
            onRetryNow: cubit.retryNow,
            onDismiss: cubit.dismiss,
          ),
      },
    );
  }
}

/// A live region, so a screen reader reads it out as it appears.
class _LiveBanner extends StatelessWidget {
  const new({
    required this.icon,
    required this.iconColor,
    required this.content,
    required this.actions,
  });

  final IconData icon;
  final Color? iconColor;
  final Widget content;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    container: true,
    child: MaterialBanner(
      leading: Icon(icon, color: iconColor),
      content: content,
      actions: actions,
    ),
  );
}

/// Readings are still saved, so it warns without the error colour and
/// offers nothing to retry.
class _NearlyFullBanner extends StatelessWidget {
  const new({required this.onDismiss});

  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return _LiveBanner(
      icon: Icons.sd_storage_outlined,
      iconColor: null,
      content: Text(l10n.storageNearlyFullBanner),
      actions: [
        TextButton(onPressed: onDismiss, child: Text(l10n.dismissButton)),
      ],
    );
  }
}

class _NotSavingBanner extends StatelessWidget {
  const new({
    required this.problem,
    required this.since,
    required this.limit,
    required this.onRetryNow,
    required this.onDismiss,
  });

  final ReadingStorageProblem problem;
  final DateTime since;
  final UnsavedLimit limit;
  final VoidCallback onRetryNow;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    // Shown in local time, as the heart rate's own times are.
    final time = since.toLocal();
    final limitLine = switch (limit) {
      UnsavedLimit.farOff => null,
      UnsavedLimit.near => l10n.unsavedLimitNear,
      UnsavedLimit.reached => l10n.unsavedLimitReached,
    };
    return _LiveBanner(
      icon: switch (problem) {
        ReadingStorageProblem.full => Icons.sd_storage_outlined,
        ReadingStorageProblem.failed => Icons.error_outline,
      },
      iconColor: theme.colorScheme.error,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(switch (problem) {
            ReadingStorageProblem.full => l10n.storageFullBanner(time),
            ReadingStorageProblem.failed => l10n.storageFailedBanner(time),
          }),
          if (limitLine case final line?) ...[
            const SizedBox(height: 4),
            Text(line, style: TextStyle(color: theme.colorScheme.error)),
          ],
        ],
      ),
      actions: [
        TextButton(onPressed: onRetryNow, child: Text(l10n.retryNowButton)),
        TextButton(onPressed: onDismiss, child: Text(l10n.dismissButton)),
      ],
    );
  }
}
