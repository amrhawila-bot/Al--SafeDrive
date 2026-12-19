import 'package:flutter_test/flutter_test.dart';
import 'package:safedrive_ai/domain/pothole.dart';
import 'package:safedrive_ai/domain/seatbelt_reminder.dart';

void main() {
  group('SeatbeltReminder (checklist only, no fake sensor)', () {
    test('unconfirmed: reminds at start then every interval', () {
      final r = SeatbeltReminder();
      final t0 = DateTime(2026, 12, 19, 2);
      r.tripStarted(t0);
      expect(r.reminderDue(t0), isTrue);
      expect(r.reminderDue(t0.add(const Duration(minutes: 1))), isFalse);
      expect(r.reminderDue(t0.add(const Duration(minutes: 2))), isTrue);
      expect(r.reminderCount, 2);
    });

    test('confirmed before trip: never reminds', () {
      final r = SeatbeltReminder()..confirm();
      final t0 = DateTime(2026, 12, 19, 2);
      r.tripStarted(t0);
      expect(r.reminderDue(t0), isFalse);
      expect(r.reminderDue(t0.add(const Duration(hours: 1))), isFalse);
    });

    test('confirming mid-trip stops reminders', () {
      final r = SeatbeltReminder();
      final t0 = DateTime(2026, 12, 19, 2);
      r.tripStarted(t0);
      expect(r.reminderDue(t0), isTrue);
      r.confirm();
      expect(r.reminderDue(t0.add(const Duration(minutes: 10))), isFalse);
    });
  });

  group('Pothole OSM alerts', () {
    test('first alert at exactly 2 km, repeats closer', () {
      expect(potholeAlertBand(2001), isNull);
      expect(potholeAlertBand(2000), 2000);
      expect(potholeAlertBand(999), 1000);
      expect(potholeAlertBand(499), 500);
      expect(potholeAlertBand(150), 200);
    });

    test('Overpass parsing derives kind and drops malformed', () {
      final hazards = parseOverpassHazards({
        'elements': [
          {
            'type': 'node',
            'id': 1,
            'lat': 30.0,
            'lon': 31.0,
            'tags': {'hazard': 'pothole'}
          },
          {
            'type': 'node',
            'id': 2,
            'lat': 30.01,
            'lon': 31.0,
            'tags': {'traffic_calming': 'bump'}
          },
          {'type': 'way', 'id': 3, 'lat': 30.0, 'lon': 31.0, 'tags': {}},
          {'type': 'node', 'id': 4, 'tags': {}},
        ]
      });
      expect(hazards.length, 2);
      expect(hazards[0].kind, 'pothole');
      expect(hazards[1].kind, 'bump');
    });
  });

  group('BumpDetector (after passing)', () {
    test('sharp jolt while moving fires once, cooldown applies', () {
      final d = BumpDetector();
      final t0 = DateTime(2026, 12, 19, 2);
      // Settle at gravity.
      for (var i = 0; i < 5; i++) {
        expect(
            d.addSample(
                now: t0.add(Duration(milliseconds: i * 100)),
                x: 0,
                y: 0,
                z: 9.81,
                speedKmh: 40),
            isFalse);
      }
      expect(
          d.addSample(
              now: t0.add(const Duration(seconds: 1)),
              x: 0,
              y: 0,
              z: 22,
              speedKmh: 40),
          isTrue);
      // Same jolt inside cooldown does not re-fire.
      expect(
          d.addSample(
              now: t0.add(const Duration(seconds: 2)),
              x: 0,
              y: 0,
              z: 22,
              speedKmh: 40),
          isFalse);
      expect(d.eventCount, 1);
    });

    test('jolt while stationary does not fire', () {
      final d = BumpDetector();
      final t0 = DateTime(2026, 12, 19, 2);
      d.addSample(now: t0, x: 0, y: 0, z: 9.81, speedKmh: 0);
      expect(
          d.addSample(
              now: t0.add(const Duration(seconds: 1)),
              x: 0,
              y: 0,
              z: 25,
              speedKmh: 0),
          isFalse);
    });
  });
}
