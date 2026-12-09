// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:pulselink/data/app_version/platform_app_version_source.dart';

import '../../helpers/app_version.dart';
import '../../helpers/recording_tracker_service.dart';

void main() {
  group('PlatformAppVersionSource', () {
    late RecordingTrackerService tracker;

    setUp(() {
      tracker = RecordingTrackerService();
    });

    PackageInfo infoWith({required String version, required String build}) =>
        PackageInfo(
          appName: 'PulseLink',
          packageName: 'com.jpeckner.pulselink',
          version: version,
          buildNumber: build,
        );

    PlatformAppVersionSource sourceReturning(PackageInfo info) =>
        PlatformAppVersionSource(
          tracker: tracker,
          loadPackageInfo: () async => info,
        );

    PlatformAppVersionSource sourceFailingWith(Exception error) =>
        PlatformAppVersionSource(
          tracker: tracker,
          loadPackageInfo: () async => throw error,
        );

    test("reads the platform's version name and build number", () async {
      final source = sourceReturning(infoWith(version: '1.0.0', build: '2'));
      expect(await source.read(), appVersionOf('1.0.0', '2'));
      expect(tracker.errors, isEmpty);
      expect(tracker.infos, isEmpty);
    });

    test('completes with null, noted as info, when the platform reports a '
        'blank version', () async {
      final source = sourceReturning(infoWith(version: '', build: '2'));
      expect(await source.read(), isNull);
      expect(tracker.errors, isEmpty);
      expect(tracker.infos.single.name, 'version');
    });

    test('completes with null, noted as info, when the platform reports a '
        'blank build number', () async {
      final source = sourceReturning(infoWith(version: '1.0.0', build: ' '));
      expect(await source.read(), isNull);
      expect(tracker.infos.single.name, 'version');
    });

    test('completes with null, tracked as non-fatal, when the platform '
        'channel fails', () async {
      final source = sourceFailingWith(
        PlatformException(code: 'failed', message: 'Something broke'),
      );
      expect(await source.read(), isNull);
      final logged = tracker.errors.single;
      expect(logged.name, 'version');
      expect(logged.error, isA<PlatformException>());
      expect(logged.fatal, isFalse);
    });

    test('completes with null, tracked as non-fatal, when the plugin is '
        'missing', () async {
      final source = sourceFailingWith(
        MissingPluginException('No implementation found'),
      );
      expect(await source.read(), isNull);
      final logged = tracker.errors.single;
      expect(logged.error, isA<MissingPluginException>());
      expect(logged.fatal, isFalse);
    });

    test('reads the real plugin by default', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      PackageInfo.setMockInitialValues(
        appName: 'PulseLink',
        packageName: 'com.jpeckner.pulselink',
        version: '1.0.0',
        buildNumber: '2',
        buildSignature: '',
      );
      final source = PlatformAppVersionSource(tracker: tracker);
      expect(await source.read(), appVersionOf('1.0.0', '2'));
    });
  });
}
