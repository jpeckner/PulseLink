// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:flutter_test/flutter_test.dart';
import 'package:pulselink/blocs/debug/demo_selection.dart';
import 'package:pulselink/blocs/live_heart_rate/live_heart_rate_cubit.dart';
import 'package:pulselink/blocs/live_heart_rate/live_heart_rate_state.dart';
import 'package:pulselink/data/switchable_strap_data_source.dart';
import 'package:pulselink/domain/debug/heart_rate_source.dart';
import 'package:pulselink/domain/strap_ble_identifier.dart';

import '../../helpers/discovered_strap.dart';
import '../../helpers/fake_demo_watch.dart';
import '../../helpers/recording_reading_store.dart';
import '../../helpers/stub_strap_data_source.dart';

void main() {
  late SwitchableStrapDataSource source;
  late LiveHeartRateCubit cubit;
  late StubStrapDataSource strap;
  late StubStrapDataSource demoSource;
  late List<StrapBleIdentifier> created;
  late FakeDemoWatch watch;
  late DemoSelection selection;

  /// What was current each time the label changed: whether the demo source
  /// was in use yet, as seen by its start count, and whether it was gone.
  late List<(HeartRateSource, {int demoStarts, bool demoDisposed})> labelled;

  setUp(() async {
    source = SwitchableStrapDataSource.empty(
      recorder: recorderFor(RecordingReadingStore()),
    );
    cubit = LiveHeartRateCubit(source: source);
    await cubit.start();
    strap = StubStrapDataSource();
    demoSource = StubStrapDataSource();
    created = [];
    watch = FakeDemoWatch();
    selection = DemoSelection(
      source: source,
      cubit: cubit,
      createStrapSource: (strapId) {
        created.add(strapId);
        return strap;
      },
      createDemoSource: () => demoSource,
      watch: watch,
    );
    labelled = [];
    selection.stream.listen(
      (label) => labelled.add((
        label,
        demoStarts: demoSource.startCount,
        demoDisposed: demoSource.isDisposed,
      )),
    );
  });

  tearDown(() async {
    await selection.close();
    await cubit.close();
    await source.dispose();
  });

  test('starts on a strap: real data, with no strap until one is picked', () {
    expect(selection.state, HeartRateSource.strap);
    expect(cubit.state, const LiveHeartRateState.noStrap());
  });

  test('toggles to demo data, labelling it before it starts', () async {
    await selection.toggle();

    expect(selection.state, HeartRateSource.demo);
    expect(demoSource.startCount, 1);
    expect(cubit.state, const LiveHeartRateState.waiting());
    expect(labelled, [
      (HeartRateSource.demo, demoStarts: 0, demoDisposed: false),
    ]);
    expect(watch.shown, [HeartRateSource.demo]);
  });

  test('toggles back to no strap, labelling a strap only once the demo '
      'source is gone', () async {
    await selection.toggle();
    await selection.toggle();

    expect(selection.state, HeartRateSource.strap);
    expect(cubit.state, const LiveHeartRateState.noStrap());
    expect(labelled.last, (
      HeartRateSource.strap,
      demoStarts: 1,
      demoDisposed: true,
    ));
    expect(watch.shown, [HeartRateSource.demo, HeartRateSource.strap]);
  });

  test('picking a strap replaces demo data, labelling a strap only once the '
      'demo source is gone', () async {
    await selection.toggle();
    await selection.select(discoveredStrapOf('strap-1'));

    expect(created, [strapIdOf('strap-1')]);
    expect(strap.startCount, 1);
    expect(selection.state, HeartRateSource.strap);
    expect(labelled.last, (
      HeartRateSource.strap,
      demoStarts: 1,
      demoDisposed: true,
    ));
    expect(watch.shown, [HeartRateSource.demo, HeartRateSource.strap]);
  });

  test('picking a strap from a strap stays labelled a strap', () async {
    await selection.select(discoveredStrapOf('strap-1'));

    expect(strap.startCount, 1);
    expect(selection.state, HeartRateSource.strap);
    expect(cubit.state, const LiveHeartRateState.waiting());
  });

  test('still switches, relabels and restarts if disposing demo data fails, '
      'and passes on the failure', () async {
    await selection.toggle();
    final failure = Exception('dispose failed');
    demoSource.disposeError = failure;

    await expectLater(
      selection.select(discoveredStrapOf('strap-1')),
      throwsA(same(failure)),
    );

    expect(strap.startCount, 1);
    expect(selection.state, HeartRateSource.strap);
    expect(watch.shown.last, HeartRateSource.strap);
  });

  test('does nothing to the label once closed', () async {
    await selection.close();

    await selection.toggle();

    expect(selection.state, HeartRateSource.strap);
    expect(watch.shown, isEmpty);
  });
}
