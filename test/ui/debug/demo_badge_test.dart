// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulselink/domain/debug/heart_rate_source.dart';
import 'package:pulselink/ui/debug/demo_badge.dart';

import '../../helpers/stub_heart_rate_source.dart';

void main() {
  late StubHeartRateSource source;

  setUp(() => source = StubHeartRateSource());
  tearDown(() => source.close());

  Future<void> pumpBadge(WidgetTester tester) =>
      // In an app bar, as in the app: its chip needs a Material ancestor.
      tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            appBar: AppBar(actions: [DemoBadge(heartRateSource: source)]),
          ),
        ),
      );

  testWidgets('shows nothing for a strap', (tester) async {
    await pumpBadge(tester);
    expect(find.text('Demo'), findsNothing);
  });

  testWidgets('says Demo while the heart rate is demo data, and goes when '
      'it stops', (tester) async {
    await pumpBadge(tester);

    source.show(HeartRateSource.demo);
    await tester.pump();
    expect(find.text('Demo'), findsOneWidget);

    source.show(HeartRateSource.strap);
    await tester.pumpAndSettle();
    expect(find.text('Demo'), findsNothing);
  });
}
