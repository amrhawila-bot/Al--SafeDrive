import 'dart:math' as math;

import 'radar.dart' show haversineMeters;

/// Road hazard (pothole / severe bump) from OpenStreetMap (ODbL).
/// Coverage is sparse and community-maintained, especially outside
/// mapped areas: absence of a hazard here never means the road is
/// clear. Alerts are advisory only.
class RoadHazard {
  final int id;
  final double lat;
  final double lon;
  final String kind; // pothole | bump | hazard
  final String? name;
  const RoadHazard({
    required this.id,
    required this.lat,
    required this.lon,
    required this.kind,
    this.name,
  });

  Map<String, Object?> toJson() => {
        'id': id,
        'lat': lat,
        'lon': lon,
        'kind': kind,
        if (name != null) 'name': name,
      };

  static RoadHazard? fromJson(Map<dynamic, dynamic> m) {
    final id = (m['id'] as num?)?.toInt();
    final lat = (m['lat'] as num?)?.toDouble();
    final lon = (m['lon'] as num?)?.toDouble();
    if (id == null || lat == null || lon == null) return null;
    return RoadHazard(
      id: id,
      lat: lat,
      lon: lon,
      kind: (m['kind'] as String?) ?? 'hazard',
      name: m['name'] as String?,
    );
  }
}

class NearestHazard {
  final RoadHazard hazard;
  final double distanceMeters;
  const NearestHazard(this.hazard, this.distanceMeters);
}

NearestHazard? nearestHazard(
    List<RoadHazard> hazards, double lat, double lon) {
  NearestHazard? best;
  for (final hazard in hazards) {
    final distance = haversineMeters(lat, lon, hazard.lat, hazard.lon);
    if (best == null || distance < best.distanceMeters) {
      best = NearestHazard(hazard, distance);
    }
  }
  return best;
}

/// First pothole alert at 2 km, repeating closer in.
const potholeAlertBandsMeters = [2000, 1000, 500, 200];

int? potholeAlertBand(double? distanceMeters) {
  if (distanceMeters == null) return null;
  int? band;
  for (final limit in potholeAlertBandsMeters) {
    if (distanceMeters <= limit) band = limit;
  }
  return band;
}

/// Parses Overpass nodes tagged as road hazards. Malformed
/// elements are dropped; kind is derived from tags, never invented
/// beyond the generic 'hazard'.
List<RoadHazard> parseOverpassHazards(Map<dynamic, dynamic> json) {
  final elements = json['elements'];
  if (elements is! List) return const [];
  final hazards = <RoadHazard>[];
  for (final element in elements.whereType<Map<dynamic, dynamic>>()) {
    if (element['type'] != 'node') continue;
    final tags = element['tags'] is Map
        ? element['tags'] as Map<dynamic, dynamic>
        : const <dynamic, dynamic>{};
    final hazardTag = tags['hazard']?.toString();
    final calming = tags['traffic_calming']?.toString();
    final kind = (hazardTag == 'pothole' || tags['pothole'] != null)
        ? 'pothole'
        : (calming == 'bump' || calming == 'hump' || calming == 'table')
            ? 'bump'
            : 'hazard';
    final hazard = RoadHazard.fromJson({
      'id': element['id'],
      'lat': element['lat'],
      'lon': element['lon'],
      'kind': kind,
      'name': (tags['name'] ?? tags['ref'])?.toString(),
    });
    if (hazard != null) hazards.add(hazard);
  }
  return hazards;
}

/// Detects a probable pothole/bump AFTER passing it, from phone
/// accelerometer samples (m/s², including gravity).
///
/// Method: track a slow baseline of acceleration magnitude; a sharp
/// deviation beyond [threshold] while moving faster than
/// [minSpeedKmh] (when speed is known) is a candidate bump.
/// This is a heuristic: phone mount, road surface and driving style
/// all affect it, so events are "possible bump", never certain.
class BumpDetector {
  final double threshold;
  final double minSpeedKmh;
  final Duration cooldown;
  double? _baseline;
  DateTime? _lastEventAt;
  int eventCount = 0;

  BumpDetector({
    this.threshold = 8.0,
    this.minSpeedKmh = 20,
    this.cooldown = const Duration(seconds: 30),
  });

  /// Returns true exactly once per detected bump.
  bool addSample({
    required DateTime now,
    required double x,
    required double y,
    required double z,
    double? speedKmh,
  }) {
    final magnitude = math.sqrt(x * x + y * y + z * z);
    final baseline = _baseline;
    if (baseline == null) {
      _baseline = magnitude;
      return false;
    }
    // Slow baseline so gravity/orientation changes are absorbed,
    // but a sudden jolt stands out.
    _baseline = baseline + (magnitude - baseline) * 0.02;
    if ((magnitude - baseline).abs() < threshold) return false;
    // Unknown speed = no audible bump alert (handling the phone
    // while parked used to trigger false pothole warnings).
    if (speedKmh == null || speedKmh < minSpeedKmh) return false;
    final last = _lastEventAt;
    if (last != null && now.difference(last) < cooldown) return false;
    _lastEventAt = now;
    eventCount++;
    return true;
  }
}
