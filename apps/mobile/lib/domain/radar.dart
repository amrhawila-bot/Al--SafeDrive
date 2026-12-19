import 'dart:math' as math;

/// Speed-camera data from OpenStreetMap (ODbL). Coverage is
/// community-maintained and may be incomplete or outdated; alerts
/// are advisory and never a substitute for road signs/limits.
class SpeedCamera {
  final int id;
  final double lat;
  final double lon;
  final String? maxspeed;
  final String? name;
  const SpeedCamera({
    required this.id,
    required this.lat,
    required this.lon,
    this.maxspeed,
    this.name,
  });

  Map<String, Object?> toJson() => {
        'id': id,
        'lat': lat,
        'lon': lon,
        if (maxspeed != null) 'maxspeed': maxspeed,
        if (name != null) 'name': name,
      };

  static SpeedCamera? fromJson(Map<dynamic, dynamic> m) {
    final id = (m['id'] as num?)?.toInt();
    final lat = (m['lat'] as num?)?.toDouble();
    final lon = (m['lon'] as num?)?.toDouble();
    if (id == null || lat == null || lon == null) return null;
    return SpeedCamera(
      id: id,
      lat: lat,
      lon: lon,
      maxspeed: m['maxspeed'] as String?,
      name: m['name'] as String?,
    );
  }
}

double haversineMeters(double lat1, double lon1, double lat2, double lon2) {
  const earthRadius = 6371000.0;
  final dLat = _rad(lat2 - lat1);
  final dLon = _rad(lon2 - lon1);
  final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(_rad(lat1)) *
          math.cos(_rad(lat2)) *
          math.sin(dLon / 2) *
          math.sin(dLon / 2);
  return earthRadius * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
}

double _rad(double deg) => deg * math.pi / 180;

class NearestCamera {
  final SpeedCamera camera;
  final double distanceMeters;
  const NearestCamera(this.camera, this.distanceMeters);
}

NearestCamera? nearestCamera(
    List<SpeedCamera> cameras, double lat, double lon) {
  NearestCamera? best;
  for (final camera in cameras) {
    final distance = haversineMeters(lat, lon, camera.lat, camera.lon);
    if (best == null || distance < best.distanceMeters) {
      best = NearestCamera(camera, distance);
    }
  }
  return best;
}

enum RadarWarning { none, approaching, imminent }

/// First alert at 1.5 km, then repeat alerts as the driver gets
/// closer (1 km, 500 m, 300 m bands).
const radarAlertBandsMeters = [1500, 1000, 500, 300];

RadarWarning radarWarning(double? distanceMeters) {
  if (distanceMeters == null) return RadarWarning.none;
  if (distanceMeters <= 500) return RadarWarning.imminent;
  if (distanceMeters <= 1500) return RadarWarning.approaching;
  return RadarWarning.none;
}

/// Smallest alert band the distance has entered, or null when still
/// farther than 1.5 km. A new (smaller) band means: alert again.
int? radarAlertBand(double? distanceMeters) {
  if (distanceMeters == null) return null;
  int? band;
  for (final limit in radarAlertBandsMeters) {
    if (distanceMeters <= limit) band = limit;
  }
  return band;
}

/// Parses an Overpass API JSON response. Only node elements with
/// coordinates are accepted; malformed elements are dropped.
List<SpeedCamera> parseOverpassCameras(Map<dynamic, dynamic> json) {
  final elements = json['elements'];
  if (elements is! List) return const [];
  final cameras = <SpeedCamera>[];
  for (final element in elements.whereType<Map<dynamic, dynamic>>()) {
    if (element['type'] != 'node') continue;
    final tags = element['tags'] is Map
        ? element['tags'] as Map<dynamic, dynamic>
        : const <dynamic, dynamic>{};
    final camera = SpeedCamera.fromJson({
      'id': element['id'],
      'lat': element['lat'],
      'lon': element['lon'],
      'maxspeed': tags['maxspeed']?.toString(),
      'name': (tags['name'] ?? tags['ref'])?.toString(),
    });
    if (camera != null) cameras.add(camera);
  }
  return cameras;
}

/// Arabic spoken distance, Google-Maps style: "كيلو ونص", "500 متر".
String spokenDistance(int meters) => switch (meters) {
      2000 => 'كيلوين',
      1500 => 'كيلو ونص',
      1000 => 'كيلو',
      _ => '$meters متر',
    };

/// Voice alert phrases with distance, spoken at the existing
/// alert bands (radar 1500/1000/500/300, hazards 2000/1000/500/200).
String radarVoiceAlert(int bandMeters) =>
    'انتبه، في رادار بعد ${spokenDistance(bandMeters)}';

String hazardVoiceAlert(String kind, int bandMeters) =>
    'انتبه، في ${kind == 'pothole' ? 'حفرة' : 'مطب'} بعد ${spokenDistance(bandMeters)}';
