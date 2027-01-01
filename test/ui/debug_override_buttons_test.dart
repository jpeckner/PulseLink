// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulselink/blocs/debug_override/debug_override_cubit.dart';
import 'package:pulselink/data/debug/debug_disk_space_store.dart';
import 'package:pulselink/data/debug_override_strap_data_source.dart';
import 'package:pulselink/domain/debug/heart_rate_source.dart';
import 'package:pulselink/ui/debug/debug_override_buttons.dart';

import '../helpers/stub_heart_rate_source.dart';

const _supported = 'Skin-contact detection: supported';
const _notSupported = 'Skin-contact detection: not supported';

void main() {
  group('DebugOverrideButtons', () {
    late DebugOverrideSettings settings;
    late DebugOverrideCubit cubit;
    late int toggles;

    setUp(() {
      settings = DebugOverrideSettings();
      cubit = DebugOverrideCubit(settings: settings, onDiskSpaceFreed: () {});
      toggles = 0;
    });

    tearDown(() => cubit.close());

    /// [heartRateSource] is where the live heart rate's data comes from.
    Future<void> pumpButtons(
      WidgetTester tester, {
      HeartRateSource heartRateSource = HeartRateSource.strap,
    }) {
      final source = StubHeartRateSource(heartRateSource);
      addTearDown(source.close);
      return tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Padding(
              // Same padding as the live screen.
              padding: const EdgeInsets.all(24),
              child: DebugOverrideButtons(
                cubit: cubit,
                heartRateSource: source,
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
      expect(buttons, findsNWidgets(4));
      expect(
        find.descendant(
          of: buttons.first,
          matching: find.text('Data source: Real strap'),
        ),
        findsOneWidget,
      );

      await tester.tap(find.text('Data source: Real strap'));
      expect(toggles, 1);

      await pumpButtons(tester, heartRateSource: HeartRateSource.demo);
      expect(find.text('Data source: Demo'), findsOneWidget);
    });

    testWidgets('are hidden until revealed', (tester) async {
      await pumpButtons(tester);
      expect(find.byType(OutlinedButton), findsNothing);

      cubit.toggleVisibility();
      await tester.pump();
      expect(find.text(_supported), findsOneWidget);
      expect(find.text('Data override: None'), findsOneWidget);
    });

    testWidgets('the condition button cycles what a detecting strap can do', (
      tester,
    ) async {
      cubit.toggleVisibility();
      await pumpButtons(tester);

      for (final label in [
        'Data override: No data (stale)',
        'Data override: No skin contact',
        'Data override: Zero bpm',
        'Data override: Implausible bpm',
        'Data override: None',
      ]) {
        await tester.tap(find.textContaining('Data override:'));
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
        'Data override: No data (stale)',
        'Data override: Zero bpm',
        'Data override: Implausible bpm',
        'Data override: None',
      ]) {
        await tester.tap(find.textContaining('Data override:'));
        await tester.pump();
        expect(find.text(label), findsOneWidget);
      }
    });

    testWidgets('switching strap from no skin contact resets to normal', (
      tester,
    ) async {
      cubit.toggleVisibility();
      await pumpButtons(tester);
      await tester.tap(find.textContaining('Data override:'));
      await tester.pump();
      await tester.tap(find.textContaining('Data override:'));
      await tester.pump();
      expect(find.text('Data override: No skin contact'), findsOneWidget);

      await tester.tap(find.text(_supported));
      await tester.pump();
      expect(find.text(_notSupported), findsOneWidget);
      expect(find.text('Data override: None'), findsOneWidget);
    });

    testWidgets('the disk space button cycles none, close to full and full', (
      tester,
    ) async {
      cubit.toggleVisibility();
      await pumpButtons(tester);
      expect(find.text('Disk space override: None'), findsOneWidget);

      await tester.tap(find.text('Disk space override: None'));
      await tester.pump();
      expect(find.text('Disk space override: Close to full'), findsOneWidget);
      expect(settings.diskSpace, DiskSpaceOverride.closeToFull);

      await tester.tap(find.text('Disk space override: Close to full'));
      await tester.pump();
      expect(find.text('Disk space override: Full'), findsOneWidget);
      expect(settings.diskSpace, DiskSpaceOverride.full);

      await tester.tap(find.text('Disk space override: Full'));
      await tester.pump();
      expect(find.text('Disk space override: None'), findsOneWidget);
    });

    testWidgets('disappear when hidden again', (tester) async {
      cubit.toggleVisibility();
      await pumpButtons(tester);
      expect(find.byType(OutlinedButton), findsNWidgets(4));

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
          await tester.tap(find.textContaining('Data override:'));
          await tester.pump();
        }
        await tester.tap(find.textContaining('Skin-contact detection:'));
        await tester.pump();
      }
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.textContaining('Disk space override:'));
        await tester.pump();
        expect(tester.takeException(), isNull);
      }
    });
  });
}
