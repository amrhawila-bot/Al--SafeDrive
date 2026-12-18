import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../domain/radar.dart';

class RadarFetchResult {
  final List<SpeedCamera> cameras;
  final bool fromCache;
  final DateTime? fetchedAt;
  final String? error;
  const RadarFetchResult(this.cameras,
      {this.fromCache = false, this.fetchedAt, this.error});
}

/// OpenStreetMap speed-camera nodes via the public Overpass API.
/// Data © OpenStreetMap contributors, ODbL. Results are cached on
/// device so alerts keep working offline for the last fetched area.
class RadarService {
  static const _cacheName = 'speed_cameras_cache.json';
  final http.Client _client;
  RadarService([http.Client? client]) : _client = client ?? http.Client();

  Future<File> _cacheFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/$_cacheName');
  }

  Future<RadarFetchResult> loadCached() async {
    try {
      final file = await _cacheFile();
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
    try {
      final response = await _client.post(
        Uri.parse('https://overpass-api.de/api/interpreter'),
        headers: {
          'User-Agent': 'SafeDriveAI/0.1 (advisory safety prototype)',
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {'data': query},
      ).timeout(const Duration(seconds: 30));
      if (response.statusCode != 200) {
        final cached = await loadCached();
        return RadarFetchResult(cached.cameras,
            fromCache: cached.cameras.isNotEmpty,
            fetchedAt: cached.fetchedAt,
            error: 'تعذر تحديث بيانات الرادار (${response.statusCode})');
      }
      final decoded = jsonDecode(response.body);
      final cameras = decoded is Map
          ? parseOverpassCameras(decoded)
          : const <SpeedCamera>[];
      final now = DateTime.now().toUtc();
      try {
        final file = await _cacheFile();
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
    } catch (_) {
      final cached = await loadCached();
      return RadarFetchResult(cached.cameras,
          fromCache: cached.cameras.isNotEmpty,
          fetchedAt: cached.fetchedAt,
          error: 'مفيش اتصال لتحديث الرادار — بنستخدم آخر بيانات محفوظة');
    }
  }
}
