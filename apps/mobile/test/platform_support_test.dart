import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safedrive_ai/data/health_bridge.dart';
import 'package:safedrive_ai/domain/platform_support.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('platform guards', () {
    test('windows desktop: health unavailable, camera expected', () {
      const s = PlatformSupport(AppPlatform.windows);
      expect(s.isDesktop, isTrue);
      expect(s.healthBridgeSupported, isFalse);
      expect(s.cameraExpected, isTrue);
      expect(s.healthUnavailableReason, contains('windows'));
    });

    test('android/ios: health bridge supported', () {
      for (final p in [AppPlatform.android, AppPlatform.ios]) {
        final s = PlatformSupport(p);
        expect(s.healthBridgeSupported, isTrue);
        expect(s.healthUnavailableReason, isNull);
      }
    });

    test('wide layout breakpoint for desktop windows', () {
      expect(PlatformSupport.isWideLayout(1280), isTrue);
      expect(PlatformSupport.isWideLayout(390), isFalse);
    });
  });

  group('health bridge on windows (no fake data)', () {
    const channel = MethodChannel('safedrive/health-windows-test');
    var channelCalled = false;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    setUp(() {
      channelCalled = false;
      messenger.setMockMethodCallHandler(channel, (call) async {
        channelCalled = true;
        return null;
      });
    });
    tearDown(() => messenger.setMockMethodCallHandler(channel, null));

    test('status is honestly unavailable without touching channel',
        () async {
      final bridge =
          HealthBridge(channel, const PlatformSupport(AppPlatform.windows));
      final status = await bridge.status();
      expect(status.availability, HealthAvailability.unavailable);
      expect(status.platform, 'windows');
      expect(status.detail, contains('unavailable on windows'));
      expect(await bridge.readLatest(), isEmpty);
      expect(await bridge.requestPermissions(), HealthPermission.unknown);
      expect(channelCalled, isFalse);
    });
  });
}
