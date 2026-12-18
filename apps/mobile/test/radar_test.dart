import 'package:flutter_test/flutter_test.dart';
import 'package:safedrive_ai/domain/radar.dart';

void main() {
  test('haversine: 0.01 degree latitude is about 1112 m', () {
    final d = haversineMeters(30.0, 31.0, 30.01, 31.0);
    expect(d, closeTo(1112, 5));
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
}
