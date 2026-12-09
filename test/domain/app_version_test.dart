// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:flutter_test/flutter_test.dart';
import 'package:pulselink/domain/app_version.dart';

import '../helpers/app_version.dart';

void main() {
  group('AppVersion', () {
    group('tryFrom', () {
      test('accepts a version name and build number', () {
        final version = AppVersion.tryFrom(name: '1.0.0', buildNumber: '2');
        expect(version?.name, '1.0.0');
        expect(version?.buildNumber, '2');
      });

      test('trims surrounding whitespace', () {
        final version = AppVersion.tryFrom(
          name: ' 1.0.0 ',
          buildNumber: '\t2\n',
        );
        expect(version?.name, '1.0.0');
        expect(version?.buildNumber, '2');
      });

      test('returns null if the name is blank', () {
        expect(AppVersion.tryFrom(name: '', buildNumber: '2'), isNull);
        expect(AppVersion.tryFrom(name: '   ', buildNumber: '2'), isNull);
      });

      test('returns null if the build number is blank', () {
        expect(AppVersion.tryFrom(name: '1.0.0', buildNumber: ''), isNull);
        expect(AppVersion.tryFrom(name: '1.0.0', buildNumber: ' '), isNull);
      });
    });

    test('has value equality', () {
      expect(appVersionOf('1.0.0', '2'), appVersionOf('1.0.0', '2'));
      expect(
        appVersionOf('1.0.0', '2').hashCode,
        appVersionOf('1.0.0', '2').hashCode,
      );
      expect(appVersionOf('1.0.0', '2'), isNot(appVersionOf('1.0.0', '3')));
      expect(appVersionOf('1.0.0', '2'), isNot(appVersionOf('1.0.1', '2')));
    });

    test('describes itself as pubspec.yaml writes it', () {
      expect(appVersionOf('1.0.0', '2').toString(), '1.0.0+2');
    });
  });
}
