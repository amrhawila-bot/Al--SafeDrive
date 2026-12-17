enum SensorSource { camera, wearable, motion, manual, demo }
enum DataQuality { good, degraded, stale, missing, denied }

class SensorEvent {
  final DateTime timestamp;
  final SensorSource source;
  final String type; // e.g. eye_closure, yawn, heart_rate
  final double? value;
  final String? unit;
  final double confidence; // 0..1
  final DataQuality quality;
  const SensorEvent({required this.timestamp, required this.source,
    required this.type, this.value, this.unit,
    this.confidence = 0, this.quality = DataQuality.good});
  bool get isUsable => quality == DataQuality.good ||
      quality == DataQuality.degraded;
}
