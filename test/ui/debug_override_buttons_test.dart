// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulselink/blocs/debug_override/debug_override_cubit.dart';
import 'package:pulselink/blocs/live_heart_rate/live_heart_rate_cubit.dart';
import 'package:pulselink/data/debug_override_strap_data_source.dart';
import 'package:pulselink/domain/heart_rate_source.dart';
import 'package:pulselink/ui/debug/debug_override_buttons.dart';

import '../helpers/stub_strap_data_source.dart';

const _supported = 'Skin-contact detection: supported';
const _notSupported = 'Skin-contact detection: not supported';

void main() {
  group('DebugOverrideButtons', () {
    late DebugOverrideStrapDataSource source;
    late DebugOverrideCubit cubit;
    late int toggles;

    setUp(() {
      source = DebugOverrideStrapDataSource(StubStrapDataSource());
      cubit = DebugOverrideCubit(source: source);
      toggles = 0;
    });

    tearDown(() => cubit.close());

    /// [heartRateSource] is where the live heart rate's data comes from.
    Future<void> pumpButtons(
      WidgetTester tester, {
      HeartRateSource heartRateSource = HeartRateSource.strap,
    }) {
      final heartRate = LiveHeartRateCubit(
        source: StubStrapDataSource(heartRateSource: heartRateSource),
      );
      addTearDown(heartRate.close);
      return tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Padding(
              // Same padding as the live screen.
              padding: const EdgeInsets.all(24),
              child: DebugOverrideButtons(
                cubit: cubit,
                heartRate: heartRate,
                onToggleDemoData: () => toggles++,
              ),
            ),
          ),
        ),
      );
    }

    testWidgets('the first button says which data is shown, and toggles '
        'it', (tester) async {
      cubit.toggleVisibility();
      await pumpButtons(tester);
      final buttons = find.byType(OutlinedButton);
      expect(buttons, findsNWidgets(3));
      expect(
        find.descendant(
          of: buttons.first,
          matching: find.text('Data: Real strap'),
        ),
        findsOneWidget,
      );

      await tester.tap(find.text('Data: Real strap'));
      expect(toggles, 1);

      await pumpButtons(tester, heartRateSource: HeartRateSource.demo);
      expect(find.text('Data: Demo'), findsOneWidget);
    });

    testWidgets('are hidden until revealed', (tester) async {
      await pumpButtons(tester);
      expect(find.byType(OutlinedButton), findsNothing);

      cubit.toggleVisibility();
      await tester.pump();
      expect(find.text(_supported), findsOneWidget);
      expect(find.text('Override: None'), findsOneWidget);
    });

    testWidgets('the condition button cycles what a detecting strap can do', (
      tester,
    ) async {
      cubit.toggleVisibility();
      await pumpButtons(tester);

      for (final label in [
        'Override: No data (stale)',
        'Override: No skin contact',
        'Override: Zero bpm',
        'Override: Implausible bpm',
        'Override: None',
      ]) {
        await tester.tap(find.textContaining('Override:'));
        await tester.pump();
        expect(find.text(label), findsOneWidget);
      }
    });

    testWidgets('a non-detecting strap skips no skin contact', (tester) async {
      cubit.toggleVisibility();
      await pumpButtons(tester);
      await tester.tap(find.text(_supported));
      await tester.pump();
      expect(find.text(_notSupported), findsOneWidget);

      for (final label in [
        'Override: No data (stale)',
        'Override: Zero bpm',
        'Override: Implausible bpm',
        'Override: None',
      ]) {
        await tester.tap(find.textContaining('Override:'));
        await tester.pump();
        expect(find.text(label), findsOneWidget);
      }
    });

    testWidgets('switching strap from no skin contact resets to normal', (
      tester,
    ) async {
      cubit.toggleVisibility();
      await pumpButtons(tester);
      await tester.tap(find.textContaining('Override:'));
      await tester.pump();
      await tester.tap(find.textContaining('Override:'));
      await tester.pump();
      expect(find.text('Override: No skin contact'), findsOneWidget);

      await tester.tap(find.text(_supported));
      await tester.pump();
      expect(find.text(_notSupported), findsOneWidget);
      expect(find.text('Override: None'), findsOneWidget);
    });

    testWidgets('disappear when hidden again', (tester) async {
      cubit.toggleVisibility();
      await pumpButtons(tester);
      expect(find.byType(OutlinedButton), findsNWidgets(3));

      cubit.toggleVisibility();
      await tester.pump();
      expect(find.byType(OutlinedButton), findsNothing);
    });

    testWidgets('every label fits a 320 px wide screen without overflow', (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(320, 640)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      cubit.toggleVisibility();
      await pumpButtons(tester);

      // Every condition on both kinds of strap.
      for (var strap = 0; strap < 2; strap++) {
        for (var i = 0; i < 4; i++) {
          expect(tester.takeException(), isNull);
          await tester.tap(find.textContaining('Override:'));
          await tester.pump();
        }
        await tester.tap(find.textContaining('Skin-contact detection:'));
        await tester.pump();
      }
      expect(tester.takeException(), isNull);
    });
  });
}
