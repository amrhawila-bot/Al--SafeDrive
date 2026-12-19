import 'package:flutter_test/flutter_test.dart';
import 'package:safedrive_ai/domain/radar.dart';

void main() {
  test('haversine: 0.01 degree latitude is about 1112 m', () {
    final d = haversineMeters(30.0, 31.0, 30.01, 31.0);
    expect(d, closeTo(1112, 5));
  });

  test('known coordinates: exactly 1500 m north alerts, 1501 m does not', () {
    // Latitude offset for 1500 m on the haversine sphere used in
    // radar.dart (R = 6371000 m): degrees(1500 / 6371000).
    const offset1500 = 0.013489824088780957;
    final d1500 = haversineMeters(30.0, 31.0, 30.0 + offset1500, 31.0);
    expect(d1500, closeTo(1500, 0.01));
    expect(radarAlertBand(d1500), 1500);
    const offset1501 = 0.013498817304840146;
    final d1501 = haversineMeters(30.0, 31.0, 30.0 + offset1501, 31.0);
    expect(d1501, closeTo(1501, 0.01));
    expect(radarAlertBand(d1501), isNull);
  });

  test('alert starts at exactly 1.5 km and repeats in closer bands', () {
    expect(radarAlertBand(1600), isNull);
    expect(radarWarning(1600), RadarWarning.none);
    expect(radarAlertBand(1500), 1500);
    expect(radarWarning(1500), RadarWarning.approaching);
    expect(radarAlertBand(1000), 1000);
    expect(radarAlertBand(700), 1000);
    expect(radarAlertBand(500), 500);
    expect(radarWarning(500), RadarWarning.imminent);
    expect(radarAlertBand(300), 300);
    expect(radarAlertBand(120), 300);
  });

  test('nearest camera and Overpass parsing drop malformed nodes', () {
    final cameras = parseOverpassCameras({
      'elements': [
        {
          'type': 'node',
          'id': 1,
          'lat': 30.01,
          'lon': 31.0,
          'tags': {'highway': 'speed_camera', 'maxspeed': '60'}
        },
        {
          'type': 'node',
          'id': 2,
          'lat': 30.001,
          'lon': 31.0,
          'tags': {'enforcement': 'maxspeed'}
        },
        {'type': 'way', 'id': 3},
        {'type': 'node', 'id': 4},
      ]
    });
    expect(cameras, hasLength(2));
    expect(cameras.first.maxspeed, '60');
    final nearest = nearestCamera(cameras, 30.0, 31.0);
    expect(nearest!.camera.id, 2);
    expect(nearest.distanceMeters, closeTo(111, 3));
  });

  test('Arabic voice alerts carry spoken distance', () {
    expect(radarVoiceAlert(1500), 'انتبه، في رادار بعد كيلو ونص');
    expect(radarVoiceAlert(1000), 'انتبه، في رادار بعد كيلو');
    expect(radarVoiceAlert(500), 'انتبه، في رادار بعد 500 متر');
    expect(radarVoiceAlert(300), 'انتبه، في رادار بعد 300 متر');
    expect(hazardVoiceAlert('bump', 2000), 'انتبه، في مطب بعد كيلوين');
    expect(hazardVoiceAlert('pothole', 500), 'انتبه، في حفرة بعد 500 متر');
  });
}
