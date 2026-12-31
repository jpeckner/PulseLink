// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pulselink/data/device_storage/device_storage_api.pigeon.dart';
import 'package:pulselink/data/device_storage/platform_device_storage.dart';

import '../../helpers/recording_tracker_service.dart';

void main() {
  group('PlatformDeviceStorage', () {
    const channel = BasicMessageChannel<Object?>(
      'dev.flutter.pigeon.pulselink.DeviceStorageApi.availableBytes',
      DeviceStorageApi.pigeonChannelCodec,
    );

    late RecordingTrackerService tracker;

    setUp(() {
      TestWidgetsFlutterBinding.ensureInitialized();
      tracker = RecordingTrackerService();
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockDecodedMessageHandler(channel, null);
    });

    void answerWith(int? bytes) {
      // Pigeon wraps each reply in a one-item list.
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockDecodedMessageHandler(channel, (_) async => <Object?>[bytes]);
    }

    Future<int?> read() =>
        PlatformDeviceStorage(tracker: tracker).availableBytes();

    test('completes with the free space the native side reads', () async {
      answerWith(123456789);
      expect(await read(), 123456789);
      expect(tracker.errors, isEmpty);
    });

    test("completes with null when the native side couldn't say", () async {
      answerWith(null);
      expect(await read(), isNull);
      expect(tracker.errors, isEmpty);
    });

    test('completes with null for a negative count', () async {
      answerWith(-1);
      expect(await read(), isNull);
    });

    test('completes with null, tracked as non-fatal, when the native side '
        'reports an error', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockDecodedMessageHandler(
            channel,
            (_) async => <Object?>['failed', 'Something broke', null],
          );
      expect(await read(), isNull);
      final logged = tracker.errors.single;
      expect(logged.name, 'storage');
      expect(logged.error, isA<PlatformException>());
      expect(logged.fatal, isFalse);
    });

    test('completes with null, tracked as non-fatal, when nothing answers '
        'on the channel', () async {
      expect(await read(), isNull);
      expect(tracker.errors.single.fatal, isFalse);
    });
  });
}
