// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulselink/l10n/l10n.dart';

/// Root widget: theming, text and the router, which builds the screens (see
/// `pulseLinkRouter`).
class PulseLinkApp extends StatelessWidget {
  const new({required this.router, super.key});

  /// Owned by the caller, which creates it once.
  final GoRouter router;

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      onGenerateTitle: (context) => context.l10n.appTitle,
      localizationsDelegates: pulseLinkLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      routerConfig: router,
    );
  }

  static ThemeData _theme(Brightness brightness) => ThemeData(
    colorScheme: ColorScheme.fromSeed(
      seedColor: Colors.red,
      brightness: brightness,
    ),
  );
}
