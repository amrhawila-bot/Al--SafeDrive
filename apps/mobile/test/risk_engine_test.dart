import 'package:flutter_test/flutter_test.dart';
import 'package:safedrive_ai/domain/risk_engine.dart';
import 'package:safedrive_ai/domain/sensor_event.dart';
import 'package:safedrive_ai/domain/vehicle_profile.dart';

SensorEvent ev(String type,
        {double? value,
        double confidence = 0.9,
        SensorSource source = SensorSource.camera,
        DataQuality quality = DataQuality.good}) =>
    SensorEvent(
        timestamp: DateTime(2026),
        source: source,
        type: type,
        value: value,
        confidence: confidence,
        quality: quality);

void main() {
  final engine = RiskEngine(vehicleProfiles.first);

  test('prolonged eye closure raises risk with evidence', () {
    final r = engine.assess([ev('eye_closure', value: 3)]);
    expect(r.level, RiskLevel.medium);
    expect(r.evidence, isNotEmpty);
  });

  test('wearable heart rate alone never raises risk', () {
    final r = engine.assess([
      ev('heart_rate', value: 150, source: SensorSource.wearable)
    ]);
    expect(r.level, RiskLevel.none);
  });

  test('missing/stale data warns instead of alerting', () {
    final r = engine.assess(
        [ev('eye_closure', value: 5, quality: DataQuality.stale)]);
    expect(r.level, RiskLevel.none);
    expect(r.missingDataWarnings, isNotEmpty);
  });

  test('motorcycle profile does not assume visible face', () {
    final moto = vehicleProfiles
        .firstWhere((p) => p.type == VehicleType.motorcycle);
    expect(moto.faceVisibleExpected, isFalse);
  });
}
