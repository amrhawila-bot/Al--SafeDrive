import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safedrive_ai/data/health_bridge.dart';
import 'package:safedrive_ai/domain/platform_support.dart';
import 'package:safedrive_ai/domain/sensor_event.dart';

// These tests mock the Android/iOS native bridge, so they must inject
// android support explicitly. Without it the bridge uses the host
// platform (windows/linux on desktop test runners) and correctly
// guards to unavailable/unknown without touching the mock channel.
const _android = PlatformSupport(AppPlatform.android);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('safedrive/health-test');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('missing native bridge -> unavailable, empty reads, no fabrication',
      () async {
    final bridge = HealthBridge(channel, _android);
    final status = await bridge.status();
    expect(status.availability, HealthAvailability.unavailable);
    expect(await bridge.readLatest(), isEmpty);
    expect(await bridge.requestPermissions(), HealthPermission.unknown);
  });

  test('denied permission is surfaced honestly', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      return switch (call.method) {
        'status' => {
            'availability': 'available',
            'permission': 'denied',
            'platform': 'android',
          },
        'requestPermissions' => 'denied',
        'readLatest' => <dynamic>[],
        _ => null,
      };
    });
    final bridge = HealthBridge(channel, _android);
    expect((await bridge.status()).permission, HealthPermission.denied);
    expect(await bridge.requestPermissions(), HealthPermission.denied);
    expect(await bridge.readLatest(), isEmpty);
  });

  test('stale reading is marked stale, fresh is good', () {
    final now = DateTime.utc(2026, 12, 17, 12);
    final fresh = HealthReading(
        type: 'heart_rate', value: 72, unit: 'bpm',
        timestamp: now.subtract(const Duration(minutes: 5)),
        source: 'health_connect');
    final stale = HealthReading(
        type: 'heart_rate', value: 72, unit: 'bpm',
        timestamp: now.subtract(const Duration(hours: 12)),
        source: 'health_connect');
    expect(fresh.qualityAt(now), DataQuality.good);
    expect(stale.qualityAt(now), DataQuality.stale);
    expect(stale.toSensorEvent(now).isUsable, isFalse);
  });

  test('malformed native maps are dropped, valid kept', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'readLatest') {
        return [
          {'type': 'heart_rate', 'value': 70, 'unit': 'bpm',
           'timestampMs': 1766000000000, 'source': 'healthkit'},
          {'type': 'steps'}, // missing value/timestamp
          'garbage',
        ];
      }
      return null;
    });
    final readings = await HealthBridge(channel, _android).readLatest();
    expect(readings, hasLength(1));
    expect(readings.single.type, 'heart_rate');
  });
}
