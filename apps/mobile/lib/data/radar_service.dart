import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../domain/pothole.dart';
import '../domain/radar.dart';

class RadarFetchResult {
  final List<SpeedCamera> cameras;
  final bool fromCache;
  final DateTime? fetchedAt;
  final String? error;
  const RadarFetchResult(this.cameras,
      {this.fromCache = false, this.fetchedAt, this.error});
}

class HazardFetchResult {
  final List<RoadHazard> hazards;
  final bool fromCache;
  final DateTime? fetchedAt;
  final String? error;
  const HazardFetchResult(this.hazards,
      {this.fromCache = false, this.fetchedAt, this.error});
}

/// OpenStreetMap speed-camera and road-hazard nodes via the public
/// Overpass API (with a mirror fallback: the main endpoint rate
/// limits with HTTP 429 under load, which previously looked like
/// "radar not working"). Data © OpenStreetMap contributors, ODbL.
/// Results are cached on device for offline alerts.
class RadarService {
  static const _cacheName = 'speed_cameras_cache.json';
  static const _hazardCacheName = 'road_hazards_cache.json';
  static const _endpoints = [
    'https://overpass-api.de/api/interpreter',
    'https://overpass.kumi.systems/api/interpreter',
  ];
  final http.Client _client;
  RadarService([http.Client? client]) : _client = client ?? http.Client();

  Future<File> _cacheFile(String name) async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/$name');
  }

  /// POSTs an Overpass query, trying each mirror until one returns
  /// HTTP 200. Returns (statusCode, body); statusCode 0 = no
  /// endpoint answered at all.
  Future<(int, String)> _postOverpass(String query) async {
    var lastStatus = 0;
    for (final endpoint in _endpoints) {
      try {
        final response = await _client.post(
          Uri.parse(endpoint),
          headers: {
            'User-Agent': 'SafeDriveAI/0.1 (advisory safety prototype)',
            'Content-Type': 'application/x-www-form-urlencoded',
          },
          body: {'data': query},
        ).timeout(const Duration(seconds: 30));
        if (response.statusCode == 200) {
          return (200, response.body);
        }
        lastStatus = response.statusCode;
      } catch (_) {
        // Try the next mirror.
      }
    }
    return (lastStatus, '');
  }

  /// Overpass/mirrors can return HTTP 200 with an HTML/XML error
  /// page (rate-limit or maintenance). Decoding that as JSON threw
  /// FormatException and previously killed the whole location flow
  /// on device, so a non-JSON body is now just "no fresh data".
  static Map<dynamic, dynamic>? decodeOverpassBody(String body) {
    try {
      final decoded = jsonDecode(body);
      return decoded is Map ? decoded : null;
    } on FormatException {
      return null;
    }
  }

  Future<RadarFetchResult> loadCached() async {
    try {
      final file = await _cacheFile(_cacheName);
      if (!await file.exists()) return const RadarFetchResult([]);
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map) return const RadarFetchResult([]);
      final cameras = (decoded['cameras'] as List? ?? const [])
          .whereType<Map<dynamic, dynamic>>()
          .map(SpeedCamera.fromJson)
          .whereType<SpeedCamera>()
          .toList();
      return RadarFetchResult(
        cameras,
        fromCache: true,
        fetchedAt: DateTime.tryParse(decoded['fetchedAt']?.toString() ?? ''),
      );
    } catch (_) {
      return const RadarFetchResult([]);
    }
  }

  Future<RadarFetchResult> fetchAround(double lat, double lon,
      {int radiusMeters = 15000}) async {
    final query = '''
[out:json][timeout:25];
(
  node["highway"="speed_camera"](around:$radiusMeters,$lat,$lon);
  node["enforcement"="maxspeed"](around:$radiusMeters,$lat,$lon);
);
out body;
''';
    final (status, body) = await _postOverpass(query);
    if (status != 200) {
      final cached = await loadCached();
      return RadarFetchResult(cached.cameras,
          fromCache: cached.cameras.isNotEmpty,
          fetchedAt: cached.fetchedAt,
          error: status == 0
              ? 'مفيش اتصال لتحديث الرادار — بنستخدم آخر بيانات محفوظة'
              : 'تعذر تحديث بيانات الرادار ($status) — بنستخدم آخر بيانات محفوظة');
    }
    final decoded = decodeOverpassBody(body);
    if (decoded == null) {
      final cached = await loadCached();
      return RadarFetchResult(cached.cameras,
          fromCache: cached.cameras.isNotEmpty,
          fetchedAt: cached.fetchedAt,
          error:
              'الموقع شغال، لكن تحديث بيانات الرادار رجع بصيغة غير صالحة — بنستخدم آخر بيانات محفوظة');
    }
    final cameras = parseOverpassCameras(decoded);
    final now = DateTime.now().toUtc();
    try {
      final file = await _cacheFile(_cacheName);
      await file.writeAsString(jsonEncode({
        'fetchedAt': now.toIso8601String(),
        'centerLat': lat,
        'centerLon': lon,
        'cameras': cameras.map((c) => c.toJson()).toList(),
      }));
    } catch (_) {
      // Cache failure must not block live alerts.
    }
    return RadarFetchResult(cameras, fetchedAt: now);
  }

  Future<HazardFetchResult> loadCachedHazards() async {
    try {
      final file = await _cacheFile(_hazardCacheName);
      if (!await file.exists()) return const HazardFetchResult([]);
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map) return const HazardFetchResult([]);
      final hazards = (decoded['hazards'] as List? ?? const [])
          .whereType<Map<dynamic, dynamic>>()
          .map(RoadHazard.fromJson)
          .whereType<RoadHazard>()
          .toList();
      return HazardFetchResult(
        hazards,
        fromCache: true,
        fetchedAt: DateTime.tryParse(decoded['fetchedAt']?.toString() ?? ''),
      );
    } catch (_) {
      return const HazardFetchResult([]);
    }
  }

  /// Potholes/bumps mapped in OSM. Coverage is sparse: an empty
  /// result means "nothing mapped nearby", never "road is clear".
  Future<HazardFetchResult> fetchHazardsAround(double lat, double lon,
      {int radiusMeters = 15000}) async {
    final query = '''
[out:json][timeout:25];
(
  node["hazard"="pothole"](around:$radiusMeters,$lat,$lon);
  node["pothole"](around:$radiusMeters,$lat,$lon);
  node["traffic_calming"~"bump|hump|table"](around:$radiusMeters,$lat,$lon);
);
out body;
''';
    final (status, body) = await _postOverpass(query);
    if (status != 200) {
      final cached = await loadCachedHazards();
      return HazardFetchResult(cached.hazards,
          fromCache: cached.hazards.isNotEmpty,
          fetchedAt: cached.fetchedAt,
          error: 'تعذر تحديث بيانات الحفر والمطبات — بنستخدم آخر بيانات محفوظة');
    }
    final decoded = decodeOverpassBody(body);
    if (decoded == null) {
      final cached = await loadCachedHazards();
      return HazardFetchResult(cached.hazards,
          fromCache: cached.hazards.isNotEmpty,
          fetchedAt: cached.fetchedAt,
          error:
              'الموقع شغال، لكن تحديث بيانات الحفر رجع بصيغة غير صالحة — بنستخدم آخر بيانات محفوظة');
    }
    final hazards = parseOverpassHazards(decoded);
    final now = DateTime.now().toUtc();
    try {
      final file = await _cacheFile(_hazardCacheName);
      await file.writeAsString(jsonEncode({
        'fetchedAt': now.toIso8601String(),
        'centerLat': lat,
        'centerLon': lon,
        'hazards': hazards.map((h) => h.toJson()).toList(),
      }));
    } catch (_) {}
    return HazardFetchResult(hazards, fetchedAt: now);
  }
}
