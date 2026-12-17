import 'package:flutter/services.dart';
import '../domain/sensor_event.dart';

/// Normalized wearable reading from Health Connect (Android) or
/// HealthKit (iOS). Values are contextual evidence only, never a
/// medical diagnosis and never a sole safety trigger.
class HealthReading {
  final String type; // heart_rate | steps | sleep_minutes | spo2 | skin_temperature
  final double value;
  final String unit;
  final DateTime timestamp;
  final String source; // health_connect | healthkit
  final String? origin; // data origin package / source name when provided
  const HealthReading({
    required this.type,
    required this.value,
    required this.unit,
    required this.timestamp,
    required this.source,
    this.origin,
  });

  /// Freshness is computed, never assumed.
  DataQuality qualityAt(DateTime now, {Duration maxAge = const Duration(hours: 6)}) {
    if (timestamp.isAfter(now.add(const Duration(minutes: 5)))) {
      return DataQuality.degraded; // clock skew
    }
    return now.difference(timestamp) <= maxAge
        ? DataQuality.good
        : DataQuality.stale;
  }

  SensorEvent toSensorEvent(DateTime now) => SensorEvent(
        timestamp: timestamp,
        source: SensorSource.wearable,
        type: type,
        value: value,
        unit: unit,
        confidence: qualityAt(now) == DataQuality.good ? 0.8 : 0.3,
        quality: qualityAt(now),
      );

  static HealthReading? fromMap(Map<dynamic, dynamic> m) {
    final type = m['type'] as String?;
    final value = (m['value'] as num?)?.toDouble();
    final ts = m['timestampMs'] as int?;
    if (type == null || value == null || ts == null) return null;
    return HealthReading(
      type: type,
      value: value,
      unit: (m['unit'] as String?) ?? '',
      timestamp: DateTime.fromMillisecondsSinceEpoch(ts, isUtc: true),
      source: (m['source'] as String?) ?? 'unknown',
      origin: m['origin'] as String?,
    );
  }
}

enum HealthAvailability { available, unavailable, updateRequired, unknown }
enum HealthPermission { granted, denied, notRequested, unknown }

class HealthStatus {
  final HealthAvailability availability;
  final HealthPermission permission;
  final String platform; // android | ios | other
  final String? detail;
  const HealthStatus(this.availability, this.permission, this.platform, [this.detail]);
}

/// Platform-channel interface implemented natively:
/// Android: HealthConnectManager.kt, iOS: HealthKitManager.swift.
/// Channel name must match native registration exactly.
class HealthBridge {
  static const MethodChannel _channel = MethodChannel('safedrive/health');
  final MethodChannel _ch;
  HealthBridge([MethodChannel? channel]) : _ch = channel ?? _channel;

  Future<HealthStatus> status() async {
    try {
      final m = await _ch.invokeMapMethod<String, dynamic>('status');
      if (m == null) {
        return const HealthStatus(
            HealthAvailability.unknown, HealthPermission.unknown, 'other');
      }
      return HealthStatus(
        switch (m['availability']) {
          'available' => HealthAvailability.available,
          'unavailable' => HealthAvailability.unavailable,
          'update_required' => HealthAvailability.updateRequired,
          _ => HealthAvailability.unknown,
        },
        switch (m['permission']) {
          'granted' => HealthPermission.granted,
          'denied' => HealthPermission.denied,
          'not_requested' => HealthPermission.notRequested,
          _ => HealthPermission.unknown,
        },
        (m['platform'] as String?) ?? 'other',
        m['detail'] as String?,
      );
    } on MissingPluginException {
      // Platform folders not generated yet / unsupported platform.
      return const HealthStatus(HealthAvailability.unavailable,
          HealthPermission.unknown, 'other', 'native bridge not registered');
    } on PlatformException catch (e) {
      return HealthStatus(HealthAvailability.unknown,
          HealthPermission.unknown, 'other', e.message);
    }
  }

  /// Requests read-only permissions. Returns resulting permission state.
  /// Note: HealthKit intentionally hides read-denial; iOS may return
  /// 'granted' (sheet completed) even if user denied individual types,
  /// in which case reads simply return no samples.
  Future<HealthPermission> requestPermissions() async {
    try {
      final r = await _ch.invokeMethod<String>('requestPermissions');
      return switch (r) {
        'granted' => HealthPermission.granted,
        'denied' => HealthPermission.denied,
        _ => HealthPermission.unknown,
      };
    } on MissingPluginException {
      return HealthPermission.unknown;
    } on PlatformException {
      return HealthPermission.denied;
    }
  }

  /// Reads latest readings within [hours]. Empty list means missing,
  /// denied, or unsupported data — never fabricated values.
  Future<List<HealthReading>> readLatest({int hours = 24}) async {
    try {
      final raw = await _ch.invokeListMethod<dynamic>(
          'readLatest', {'hours': hours});
      if (raw == null) return const [];
      return raw
          .whereType<Map<dynamic, dynamic>>()
          .map(HealthReading.fromMap)
          .whereType<HealthReading>()
          .toList();
    } on MissingPluginException {
      return const [];
    } on PlatformException {
      return const [];
    }
  }
}
